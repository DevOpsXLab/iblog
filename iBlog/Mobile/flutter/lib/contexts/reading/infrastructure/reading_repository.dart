import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/http/client.dart';
import '../../../shared/providers.dart';
import '../../../shared/storage/offline_cache.dart';
import '../domain/post.dart';

final offlineCacheProvider = Provider((ref) => OfflineCache(ref.watch(sharedPrefsProvider)));

final readingRepositoryProvider = Provider((ref) => ReadingRepository(ref.watch(httpProvider), ref.watch(offlineCacheProvider)));

class ReadingRepository {
  ReadingRepository(this.http, [this.cache]);
  final HttpClient http;

  /// Offline fallback for first feed pages and opened stories.
  final OfflineCache? cache;

  Future<R> _cached<R>(String key, String path, R Function(Object?) f, {Map<String, Object?>? query}) async {
    final c = cache;
    if (c == null) return http.get(path, f, query: query);
    final body = await c.through(key, () => http.call(path, query: query));
    return HttpClient.parse(path, body, f);
  }

  Future<Paged<Post>> feed(FeedSource s, PageRequest r) {
    final (path, q) = s.endpoint;
    final query = {...q, ...r.query};
    final first = r.cursor == null && (r.page ?? 1) <= 1;
    if (!first) return http.get(path, (b) => Paged.parse(b, Post.fromJson), query: query);
    final key = 'feed:$path?${q.entries.map((e) => '${e.key}=${e.value}').join('&')}';
    return _cached(key, path, (b) => Paged.parse(b, Post.fromJson), query: query);
  }

  Future<Post> bySlug(String slug) =>
      _cached('slug:$slug', '/slug/${Uri.encodeComponent(slug)}', (b) => dataObj(b, Post.fromJson));
  Future<Post> byId(int id) => _cached('post:$id', '/posts/$id', (b) => dataObj(b, Post.fromJson));
  Future<List<Post>> trending() => http.get('/posts/trending', (b) => dataList(b, Post.fromJson), query: {'limit': 6});
  Future<List<Post>> related(int id) => http.get('/posts/$id/related', (b) => dataList(b, Post.fromJson));
  Future<List<Tag>> tags() => http.get('/tags', (b) => dataList(b, Tag.fromJson));
  Future<Profile> profile(String u) => http.get('/users/${Uri.encodeComponent(u)}', (b) => dataObj(b, Profile.fromJson));
  Future<List<UserSummary>> suggestions() =>
      http.get('/me/suggestions/users', (b) => dataList(b, UserSummary.fromJson), query: {'limit': 3});

  Future<void> view(int id) => http.call('/posts/$id/view', method: 'POST').then((_) {}, onError: (_) {});
  Future<void> read(int id, double progress) =>
      http.call('/posts/$id/read', method: 'POST', body: {'progress': progress}).then((_) {}, onError: (_) {});
}

final postBySlugProvider = FutureProvider.autoDispose.family<Post, String>(
  (ref, slug) => ref.watch(readingRepositoryProvider).bySlug(slug),
);
final postByIdProvider = FutureProvider.autoDispose.family<Post, int>(
  (ref, id) => ref.watch(readingRepositoryProvider).byId(id),
);
final trendingProvider = FutureProvider.autoDispose((ref) => ref.watch(readingRepositoryProvider).trending());
final relatedProvider = FutureProvider.autoDispose.family<List<Post>, int>(
  (ref, id) => ref.watch(readingRepositoryProvider).related(id),
);
final tagsProvider = FutureProvider((ref) => ref.watch(readingRepositoryProvider).tags());
final profileProvider = FutureProvider.autoDispose.family<Profile, String>(
  (ref, u) => ref.watch(readingRepositoryProvider).profile(u),
);
final suggestionsProvider = FutureProvider.autoDispose((ref) => ref.watch(readingRepositoryProvider).suggestions());
