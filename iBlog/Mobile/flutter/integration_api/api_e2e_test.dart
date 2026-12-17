// End-to-end contract test against a running gateway. Not part of `flutter test`.
//   flutter test integration_api --dart-define=API_URL=http://localhost:8088 \
//     --dart-define=ADMIN_LOGIN=admin --dart-define=ADMIN_PASSWORD=...
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iblog_mobile/contexts/account/infrastructure/account_security_repository.dart';
import 'package:iblog_mobile/contexts/admin/infrastructure/admin_repository.dart';
import 'package:iblog_mobile/contexts/collections/infrastructure/collections_repository.dart';
import 'package:iblog_mobile/contexts/engagement/infrastructure/engagement_repository.dart';
import 'package:iblog_mobile/contexts/identity/domain/account.dart';
import 'package:iblog_mobile/contexts/identity/infrastructure/account_repository.dart';
import 'package:iblog_mobile/contexts/publishing/domain/story.dart';
import 'package:iblog_mobile/contexts/publishing/infrastructure/story_repository.dart';
import 'package:iblog_mobile/contexts/reading/domain/post.dart';
import 'package:iblog_mobile/contexts/reading/infrastructure/reading_repository.dart';
import 'package:iblog_mobile/shared/env.dart';
import 'package:iblog_mobile/shared/http/client.dart';

const adminLogin = String.fromEnvironment('ADMIN_LOGIN', defaultValue: 'admin');
const adminPassword = String.fromEnvironment('ADMIN_PASSWORD');
const mailpit = String.fromEnvironment('MAILPIT_URL', defaultValue: 'http://localhost:8025');

/// Reads the verification code from the latest email to `to` (dev mail catcher).
Future<String> verificationCode(String to) async {
  final d = Dio(BaseOptions(baseUrl: mailpit));
  for (var i = 0; i < 20; i++) {
    final list = await d.get<Map<String, dynamic>>('/api/v1/search', queryParameters: {'query': 'to:$to', 'limit': 1});
    final msgs = (list.data!['messages'] as List?) ?? const [];
    if (msgs.isNotEmpty) {
      final m = await d.get<Map<String, dynamic>>('/api/v1/message/${msgs.first['ID']}');
      final code = RegExp(r'code=([A-Za-z0-9_-]+)').firstMatch(m.data!['Text'] as String)?[1];
      if (code != null) return code;
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
  throw StateError('no verification email for $to');
}

class Actor {
  Actor() : tokens = TokenStore(MemoryTokenPersistence()) {
    http = HttpClient(tokens: tokens, locale: () => 'en', baseUrl: apiBase, dio: Dio());
  }
  final TokenStore tokens;
  late final HttpClient http;
  late final account = AccountRepository(http);
  late final reading = ReadingRepository(http);
  late final engagement = EngagementRepository(http);
  late final stories = StoryRepository(http);
  late final collections = CollectionsRepository(http);
  late final security = AccountSecurityRepository(http);
  late final admin = AdminRepository(http);

  void use(Session s) => tokens.set(StoredToken(s.token, s.expiresAt));
}

void main() {
  final stamp = DateTime.now().millisecondsSinceEpoch % 100000000;
  final writer = Actor(), reader = Actor(), boss = Actor();
  late Post published;

  test('public config and feed parse', () async {
    final cfg = await Actor().account.config();
    expect(cfg.captchaSiteKey, isA<String>());
    await Actor().reading.feed(const LatestFeed(), const PageRequest(limit: 5));
    await Actor().reading.tags();
    await Actor().reading.trending();
  });

  /// Fixed accounts reused across runs: signup is rate limited per IP, so
  /// register only when sign in fails, and verify email only once.
  Future<void> ensure(Actor a, String name) async {
    const pw = 'Fl8-e2e-Kx92!q';
    try {
      final r = await a.account.login(name, pw);
      a.use((r as LoggedIn).session);
    } on ApiError catch (e) {
      if (e.status != 401) rethrow;
      a.use(await a.account.register(username: name, email: '$name@e2e.test', password: pw));
    }
    if (!(await a.account.me()).emailVerified) {
      await a.security.verifyEmail(await verificationCode('$name@e2e.test'));
    }
    expect((await a.account.me()).emailVerified, isTrue);
  }

  test('writer and reader accounts: sign in or register, verify email', () async {
    await ensure(writer, 'e2e_writer');
    await ensure(reader, 'e2e_reader');
    expect((await writer.account.me()).username, 'e2e_writer');
  });

  test('wrong password is a 401 problem', () async {
    await expectLater(
      Actor().account.login('e2e_writer', 'wrong-pass-$stamp'),
      throwsA(isA<ApiError>().having((e) => e.status, 'status', anyOf(401, 400, 429))),
    );
  });

  test('profile update', () async {
    final u = await writer.account.updateProfile(displayName: 'Writer E2E', bio: 'bio', avatarUrl: '');
    expect(u.displayName, 'Writer E2E');
  });

  test('draft, publish, read by slug and id', () async {
    final draft = await writer.stories.create(const StoryForm(title: 'E2E story', body: 'Hello **world**.\n\nSecond paragraph here.', tags: ['e2e', 'Flutter']));
    expect(draft.status, 'draft');
    published = await writer.stories.update(
      draft.id,
      const StoryForm(title: 'E2E story', subtitle: 'From the Flutter app', body: 'Hello **world**.\n\nSecond paragraph here.', status: 'published', tags: ['e2e', 'flutter']),
    );
    expect(published.status, 'published');
    expect((await reader.reading.bySlug(published.slug)).id, published.id);
    expect((await reader.reading.byId(published.id)).title, 'E2E story');
    final mine = await writer.reading.feed(const MineFeed('published'), const PageRequest(limit: 10));
    expect(mine.items.map((p) => p.id), contains(published.id));
    await reader.reading.view(published.id);
    await reader.reading.read(published.id, 0.95);
  });

  test('revisions list', () async {
    final revs = await writer.stories.revisions(published.id);
    expect(revs, isA<List>());
  });

  test('engagement: clap, bookmark, follow, comment thread, like', () async {
    final clapped = await reader.engagement.clap(published.id, 3);
    expect(clapped.myClaps, 3);
    await reader.engagement.bookmark(published.id, true);
    final saved = await reader.reading.feed(const BookmarksFeed(), const PageRequest(limit: 10));
    expect(saved.items.map((p) => p.id), contains(published.id));
    await reader.engagement.follow('e2e_writer', true);
    expect((await reader.reading.profile('e2e_writer')).isFollowing, isTrue);

    final c = await reader.engagement.comment(published.id, 'Nice one');
    final reply = await writer.engagement.comment(published.id, 'Thanks', parentId: c.id);
    expect(reply.parentId, c.id);
    await writer.engagement.likeComment(c.id, true);
    final list = await reader.engagement.comments(published.id, const PageRequest(limit: 50));
    expect(list.items.length, greaterThanOrEqualTo(2));
    final edited = await reader.engagement.editComment(c.id, 'Nice one!');
    expect(edited.text, 'Nice one!');
  });

  test('notifications reach the writer', () async {
    final n = await writer.engagement.notifications(const PageRequest(limit: 20));
    expect(n.page.items, isNotEmpty);
    await writer.engagement.markAllRead();
    expect((await writer.engagement.notifications(const PageRequest(limit: 1))).unread, 0);
    expect(await writer.engagement.streamTicket(), isNotEmpty);
  });

  test('lists, highlights, series', () async {
    final l = await reader.collections.createList('E2E list $stamp', 'desc', false);
    await reader.collections.setListPost(l.slug, published.id, true);
    final inList = await reader.collections.myLists(const PageRequest(limit: 20), postId: published.id);
    expect(inList.items.firstWhere((x) => x.slug == l.slug).contains, isTrue);
    await reader.collections.removeList(l.slug);

    await reader.collections.addHighlight(published.id, 0, 5);
    final h = await reader.collections.highlights(published.id);
    expect(h.mine, isNotEmpty);

    final s = await writer.collections.createSeries('E2E series $stamp', '');
    await writer.collections.setSeriesPosts(s.slug, [published.id]);
    expect((await writer.collections.series(s.slug)).posts.single.postId, published.id);
    expect((await reader.collections.seriesOfPost(published.id))?.series?.slug, s.slug);
    await writer.collections.removeSeries(s.slug);
  });

  test('account security reads', () async {
    expect(await writer.security.devices(), isNotEmpty);
    expect((await writer.security.mfa()).enabled, isFalse);
    await writer.security.followTag('e2e', true);
    expect(await writer.security.followedTags(), contains('e2e'));
    await writer.stories.pin(published.id);
    expect((await reader.reading.profile('e2e_writer')).pinnedPostId, published.id);
  });

  test('report, then admin sees and resolves it', () async {
    await reader.engagement.report('post', published.id, 'spam', 'e2e check');
    expect((await reader.reading.byId(published.id)).id, published.id);
    if (adminPassword.isEmpty) {
      markTestSkipped('ADMIN_PASSWORD not set');
      return;
    }
    final login = await boss.account.login(adminLogin, adminPassword);
    boss.use((login as LoggedIn).session);
    final perms = await boss.admin.permissions();
    expect(perms.isAdmin, isTrue, reason: 'admin account must hold an admin permission');
    expect((await reader.admin.permissions()).isAdmin, isFalse);

    if (perms.can('stats.read')) {
      expect((await boss.admin.stats()).users, greaterThan(0));
      await boss.admin.analytics(30);
    }
    final open = await boss.admin.reports('open', const PageRequest(limit: 50));
    final mineReport = open.items.firstWhere((r) => r.targetId == published.id);
    final decided = await boss.admin.decide(mineReport, 'dismissed', false);
    expect(decided.status, 'dismissed');
    await boss.admin.comments(const PageRequest(limit: 5));
    final users = await boss.admin.users('e2e_reader', const PageRequest(limit: 5));
    expect(users.items.map((u) => u.username), contains('e2e_reader'));
    await boss.admin.putBan('e2e_reader', 'e2e suspension', DateTime.now().add(const Duration(days: 1)));
    expect((await boss.admin.ban('e2e_reader'))?.kind, 'suspended');
    await boss.admin.liftBan('e2e_reader');
    expect(await boss.admin.ban('e2e_reader'), isNull);
  });

  test('clean up: delete story, sign out', () async {
    await writer.stories.remove(published.id);
    await expectLater(reader.reading.byId(published.id), throwsA(isA<ApiError>()));
    await writer.account.logout();
  });
}
