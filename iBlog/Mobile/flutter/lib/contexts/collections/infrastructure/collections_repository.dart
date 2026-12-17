import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/http/client.dart';
import '../../../shared/providers.dart';
import '../../reading/domain/post.dart';
import '../domain/collections.dart';

final collectionsRepositoryProvider = Provider((ref) => CollectionsRepository(ref.watch(httpProvider)));

String _e(String s) => Uri.encodeComponent(s);

class CollectionsRepository {
  CollectionsRepository(this.http);
  final HttpClient http;

  // Reading lists
  Future<Paged<ReadingList>> myLists(PageRequest r, {int? postId}) =>
      http.get('/me/lists', (b) => Paged.parse(b, ReadingList.fromJson), query: {...r.query, 'post_id': postId});
  Future<Paged<ReadingList>> listsOf(String u, PageRequest r) =>
      http.get('/users/${_e(u)}/lists', (b) => Paged.parse(b, ReadingList.fromJson), query: r.query);
  Future<ReadingList> list(String slug) => http.get('/lists/${_e(slug)}', (b) => dataObj(b, ReadingList.fromJson));
  Future<ReadingList> createList(String name, String description, bool private) => http.send(
        '/lists',
        'POST',
        (b) => dataObj(b, ReadingList.fromJson),
        body: {'name': name.trim(), 'description': description.trim(), 'private': private},
      );
  Future<ReadingList> updateList(String slug, String name, String description, bool private) => http.send(
        '/lists/${_e(slug)}',
        'PATCH',
        (b) => dataObj(b, ReadingList.fromJson),
        body: {'name': name.trim(), 'description': description.trim(), 'private': private},
      );
  Future<void> removeList(String slug) => http.call('/lists/${_e(slug)}', method: 'DELETE');
  Future<void> setListPost(String slug, int postId, bool on) =>
      http.call('/lists/${_e(slug)}/posts/$postId', method: on ? 'PUT' : 'DELETE');

  // Series
  Future<List<Series>> seriesOf(String u) => http.get('/users/${_e(u)}/series', (b) => dataList(b, Series.fromJson));
  Future<Series> series(String slug) => http.get('/series/${_e(slug)}', (b) => dataObj(b, Series.fromJson));

  /// Where a post sits in its series; null when it is in none (404).
  Future<SeriesPlace?> seriesOfPost(int id) async {
    try {
      return await http.get('/posts/$id/series', (b) => dataObj(b, SeriesPlace.fromJson));
    } on ApiError catch (e) {
      if (e.isNotFound) return null;
      rethrow;
    }
  }

  Future<Series> createSeries(String title, String description) => http.send(
        '/series',
        'POST',
        (b) => dataObj(b, Series.fromJson),
        body: {'title': title.trim(), 'description': description.trim()},
      );
  Future<Series> updateSeries(String slug, String title, String description) => http.send(
        '/series/${_e(slug)}',
        'PATCH',
        (b) => dataObj(b, Series.fromJson),
        body: {'title': title.trim(), 'description': description.trim()},
      );
  Future<void> removeSeries(String slug) => http.call('/series/${_e(slug)}', method: 'DELETE');
  Future<void> setSeriesPosts(String slug, List<int> postIds) =>
      http.call('/series/${_e(slug)}/posts', method: 'PUT', body: {'post_ids': postIds});

  // Highlights
  Future<({List<Highlight> top, List<Highlight> mine})> highlights(int postId) => http.get(
        '/posts/$postId/highlights',
        (b) {
          final d = asMap(dataOf(b));
          return (top: asList(d['top'], Highlight.fromJson), mine: asList(d['mine'], Highlight.fromJson));
        },
      );
  Future<void> addHighlight(int postId, int start, int end) =>
      http.call('/posts/$postId/highlights', method: 'POST', body: {'start': start, 'end': end});
  Future<void> removeHighlight(int id) => http.call('/highlights/$id', method: 'DELETE');

  // Publications
  Future<List<Publication>> myPublications() => http.get('/me/publications', (b) => dataList(b, Publication.fromJson));
  Future<Publication> publication(String slug) =>
      http.get('/publications/${_e(slug)}', (b) => dataObj(b, Publication.fromJson));
  Future<List<Member>> members(String slug) =>
      http.get('/publications/${_e(slug)}/members', (b) => dataList(b, Member.fromJson));
  Future<Paged<Post>> publicationPosts(String slug, PageRequest r) =>
      http.get('/publications/${_e(slug)}/posts', (b) => Paged.parse(b, Post.fromJson), query: r.query);
  Future<Publication> createPublication(String slug, String name, String description) => http.send(
        '/publications',
        'POST',
        (b) => dataObj(b, Publication.fromJson),
        body: {'slug': slug.trim(), 'name': name.trim(), 'description': description.trim()},
      );
  Future<Publication> updatePublication(String slug, String name, String description, String avatarUrl) => http.send(
        '/publications/${_e(slug)}',
        'PATCH',
        (b) => dataObj(b, Publication.fromJson),
        body: {'name': name.trim(), 'description': description.trim(), 'avatar_url': avatarUrl},
      );
  Future<void> removePublication(String slug) => http.call('/publications/${_e(slug)}', method: 'DELETE');
  Future<void> setMember(String slug, String u, String role) =>
      http.call('/publications/${_e(slug)}/members/${_e(u)}', method: 'PUT', body: {'role': role});
  Future<void> removeMember(String slug, String u) =>
      http.call('/publications/${_e(slug)}/members/${_e(u)}', method: 'DELETE');
}

final listProvider = FutureProvider.autoDispose.family<ReadingList, String>(
  (ref, slug) => ref.watch(collectionsRepositoryProvider).list(slug),
);
final seriesProvider = FutureProvider.autoDispose.family<Series, String>(
  (ref, slug) => ref.watch(collectionsRepositoryProvider).series(slug),
);
final seriesOfUserProvider = FutureProvider.autoDispose.family<List<Series>, String>(
  (ref, u) => ref.watch(collectionsRepositoryProvider).seriesOf(u),
);
final seriesOfPostProvider = FutureProvider.autoDispose.family<SeriesPlace?, int>(
  (ref, id) => ref.watch(collectionsRepositoryProvider).seriesOfPost(id),
);
final highlightsProvider = FutureProvider.autoDispose.family(
  (ref, int id) => ref.watch(collectionsRepositoryProvider).highlights(id),
);
final myPublicationsProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(collectionsRepositoryProvider).myPublications(),
);
final publicationProvider = FutureProvider.autoDispose.family<Publication, String>(
  (ref, slug) => ref.watch(collectionsRepositoryProvider).publication(slug),
);
final membersProvider = FutureProvider.autoDispose.family<List<Member>, String>(
  (ref, slug) => ref.watch(collectionsRepositoryProvider).members(slug),
);
