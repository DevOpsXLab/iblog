import 'package:flutter_test/flutter_test.dart';
import 'package:iblog_mobile/contexts/account/domain/account.dart';
import 'package:iblog_mobile/contexts/collections/domain/collections.dart';
import 'package:iblog_mobile/contexts/engagement/domain/engagement.dart';
import 'package:iblog_mobile/contexts/identity/domain/account.dart';
import 'package:iblog_mobile/contexts/preferences/domain/reading.dart';
import 'package:iblog_mobile/contexts/publishing/domain/markdown_format.dart';
import 'package:iblog_mobile/contexts/publishing/domain/story.dart';
import 'package:iblog_mobile/contexts/reading/domain/post.dart';
import 'package:iblog_mobile/shared/format.dart';
import 'package:iblog_mobile/shared/http/page.dart';
import 'package:iblog_mobile/shared/i18n/i18n.dart';

void main() {
  group('reading', () {
    test('post path falls back to /p/ without an author', () {
      expect(Post.fromJson({'id': 1, 'title': 't', 'slug': 's', 'author': 'ann'}).path, '/@ann/s');
      expect(Post.fromJson({'id': 1, 'title': 't', 'slug': 's'}).path, '/p/s');
    });

    test('post tolerates Go nulls', () {
      final p = Post.fromJson({'id': 2, 'title': 't', 'slug': 's', 'tags': null, 'published_at': null});
      expect(p.tags, isEmpty);
      expect(p.readingTime, 1);
      expect(p.publishedAt, isNull);
    });

    test('excerpt strips markdown and cuts at a word', () {
      expect(excerpt('# Hi **there** [link](http://x) `c`'), 'Hi there link c');
      final long = List.filled(50, 'word').join(' ');
      final e = excerpt(long, 20);
      expect(e.endsWith('…'), isTrue);
      expect(e.length, lessThanOrEqualTo(21));
    });

    test('compact numbers', () {
      expect(compact(999), '999');
      expect(compact(1200), '1.2K');
      expect(compact(2000000), '2M');
    });
  });

  group('paging', () {
    test('null data is an empty page', () {
      final p = Paged.parse({'data': null, 'meta': {'has_more': false}}, Tag.fromJson);
      expect(p.items, isEmpty);
      expect(nextPageRequest(p.meta), isNull);
    });

    test('cursor wins over page', () {
      final p = Paged.parse({'data': [], 'meta': {'page': 2, 'has_more': true, 'next_cursor': 'abc'}}, Tag.fromJson);
      expect(nextPageRequest(p.meta, 10)!.cursor, 'abc');
      final q = Paged.parse({'data': [], 'meta': {'page': 2, 'has_more': true}}, Tag.fromJson);
      expect(nextPageRequest(q.meta)!.page, 3);
    });
  });

  group('identity', () {
    test('login result: session or mfa', () {
      final s = LoginResult.fromJson({'token': 't', 'expires_at': 'x', 'user': {'id': 1, 'username': 'a'}});
      expect(s, isA<LoggedIn>());
      final m = LoginResult.fromJson({'mfa_required': true, 'mfa_token': 'm'});
      expect((m as MfaRequired).mfaToken, 'm');
    });

    test('validators match server rules', () {
      expect(Validate.username('ab'), isNotNull);
      expect(Validate.username('abc_1'), isNull);
      expect(Validate.newPassword('1234567'), isNotNull);
      expect(Validate.newPassword('12345678'), isNull);
      expect(Validate.newPassword('é' * 37), isNotNull); // 74 bytes
      expect(Validate.email('a@b.co'), isNull);
      expect(Validate.code('123456'), isNull);
    });
  });

  group('engagement', () {
    test('claps cap at 50', () {
      expect(addClaps(10, 49, 5), (claps: 11, myClaps: 50, added: 1));
      expect(addClaps(10, 50, 1).added, 0);
    });

    test('threads replies, orphans become roots', () {
      final c = [
        Comment(id: 2, postId: 1, parentId: 1, text: 'r', createdAt: '2026-01-02'),
        Comment(id: 1, postId: 1, text: 'a', createdAt: '2026-01-01'),
        Comment(id: 3, postId: 1, parentId: 99, text: 'o', createdAt: '2026-01-03'),
      ];
      final roots = threadComments(c);
      expect(roots.map((n) => n.comment.id), [1, 3]);
      expect(roots.first.replies.single.comment.id, 2);
    });

    test('report note required for other', () {
      expect(validateReport('other', ''), isNotNull);
      expect(validateReport('spam', ''), isNull);
    });

    test('backoff doubles to a cap', () {
      expect(nextDelay(firstDelay), const Duration(seconds: 4));
      expect(nextDelay(const Duration(seconds: 50)), const Duration(seconds: 60));
    });
  });

  group('collections', () {
    test('rune range finds text with loose whitespace', () {
      expect(runeRange('Hello **big** world', 'big world'), (start: 8, end: 19));
      expect(runeRange('😀 abc', 'abc'), (start: 2, end: 5));
      expect(runeRange('abc', 'zzz'), isNull);
    });

    test('move and canManage', () {
      expect(move([1, 2, 3], 0, 2), [2, 3, 1]);
      expect(canManage('owner', 'editor'), isTrue);
      expect(canManage('editor', 'editor'), isFalse);
      expect(canManage('writer', 'writer'), isFalse);
    });

    test('slugify', () => expect(slugify('Hello, World  Go!'), 'hello-world-go'));
  });

  group('account', () {
    test('secret grouping and TOTP uri check', () {
      expect(groupSecret('ABCDEFGHIJ'), 'ABCD EFGH IJ');
      expect(isTotpUri('otpauth://totp/iBlog:a?secret=JBSWY3DP&issuer=iBlog'), isTrue);
      expect(isTotpUri('https://evil/?secret=JBSWY3DP'), isFalse);
    });

    test('device description', () {
      expect(describeDevice('Mozilla/5.0 (Macintosh; Intel Mac OS X) Chrome/120 Safari/537'), 'Chrome on macOS');
      expect(deviceKind('Mozilla/5.0 (iPhone; CPU iPhone OS 17_0)'), 'mobile');
      expect(describeDevice(''), 'Unknown device');
    });
  });

  group('publishing', () {
    test('story validation', () {
      expect(const StoryForm().validate()['title'], isNotNull);
      expect(const StoryForm(title: 't', status: 'published').validate()['body'], isNotNull);
      expect(const StoryForm(title: 't').validate(), isEmpty);
      final past = StoryForm(title: 't', body: 'b', status: 'scheduled', publishAt: DateTime(2000));
      expect(past.validate()['publishAt'], isNotNull);
      expect(const StoryForm(title: 't', tags: ['a', 'b', 'c', 'd', 'e', 'f']).validate()['tags'], isNotNull);
    });

    test('toDraft normalises tags and drops publish_at unless scheduled', () {
      final d = StoryForm(title: ' t ', tags: const [' Go', 'go', 'Dart'], publishAt: DateTime(2030)).toDraft();
      expect(d['title'], 't');
      expect(d['tags'], ['go', 'dart']);
      expect(d['publish_at'], isNull);
    });

    test('local draft round trip and version guard', () {
      const f = StoryForm(title: 'x', body: 'y');
      final back = parseDraft(serializeDraft(3, f));
      expect(back!.postId, 3);
      expect(back.form.body, 'y');
      expect(parseDraft('{"v":99,"form":{}}'), isNull);
      expect(parseDraft('not json'), isNull);
    });

    test('markdown format wraps and toggles lines', () {
      final b = applyFormat('hello', (start: 0, end: 5), Format.bold);
      expect(b.text, '**hello**');
      expect(b.selection, (start: 2, end: 7));
      final h = applyFormat('one\ntwo', (start: 0, end: 7), Format.ul);
      expect(h.text, '- one\n- two');
      expect(applyFormat(h.text, (start: 0, end: h.text.length), Format.ul).text, 'one\ntwo');
      expect(applyFormat('a', (start: 1, end: 1), Format.ol).text, '1. a');
      expect(insertImage('ab', (start: 1, end: 1), '/x.png').text, 'a\n![image](/x.png)\nb');
      expect(wordCount('  a b  c '), 3);
    });

    test('read ratio as percent', () {
      expect(pct(0.42), '42%');
      expect(pct(42), '42%');
    });
  });

  group('preferences', () {
    test('normalize repairs stored prefs', () {
      final p = ReadingPrefs.normalize({'palette': 'nope', 'typeStep': 99, 'bold': 'yes'});
      expect(p.palette, 'galaxy');
      expect(p.typeStep, typeStepMax);
      expect(p.bold, isFalse);
    });

    test('bionic bolds word starts, skips code and links', () {
      expect(bionicMarkdown('reading fast'), '**rea**ding **fa**st');
      expect(bionicMarkdown('```\ncode here\n```'), '```\ncode here\n```');
      expect(bionicMarkdown('see [link](http://x)'), 'see [link](http://x)');
    });
  });

  group('i18n', () {
    test('falls back to English then key, fills vars', () {
      expect(translate('uz', 'nav.search'), 'Qidirish');
      expect(translate('xx', 'nav.search'), 'Search');
      expect(translate('en', 'missing.key'), 'missing.key');
      expect(translate('en', 'nav.notificationsUnread', {'n': 3}), 'Notifications, 3 unread');
      expect(pickLang('ru-RU'), 'ru');
      expect(pickLang('de'), 'uz');
    });
  });
}
