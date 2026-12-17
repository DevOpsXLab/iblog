import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/http/client.dart';
import '../../../shared/providers.dart';
import '../../reading/domain/post.dart';
import '../domain/story.dart';

final storyRepositoryProvider = Provider((ref) => StoryRepository(ref.watch(httpProvider)));

class StoryRepository {
  StoryRepository(this.http);
  final HttpClient http;

  Future<Post> create(StoryForm f) => http.send('/posts', 'POST', (b) => dataObj(b, Post.fromJson), body: f.toDraft());
  Future<Post> update(int id, StoryForm f) => http.send('/posts/$id', 'PUT', (b) => dataObj(b, Post.fromJson), body: f.toDraft());
  Future<void> remove(int id) => http.call('/posts/$id', method: 'DELETE');

  Future<Paged<PostStat>> stats(PageRequest r) => http.get('/me/stats', (b) => Paged.parse(b, PostStat.fromJson), query: r.query);
  Future<List<DayStat>> daily(int id, [int days = 30]) =>
      http.get('/me/stats/$id', (b) => parseDaily(dataOf(b)), query: {'days': days});

  Future<void> pin(int? postId) =>
      postId == null ? http.call('/me/pin', method: 'DELETE') : http.call('/me/pin', method: 'PUT', body: {'post_id': postId});

  Future<Post> importUrl(String url) =>
      http.send('/posts/import', 'POST', (b) => dataObj(b, Post.fromJson), body: {'url': url.trim()});

  Future<List<Revision>> revisions(int id) => http.get('/posts/$id/revisions', (b) => dataList(b, Revision.fromJson));
  Future<RevisionDetail> revision(int id, int v) =>
      http.get('/posts/$id/revisions/$v', (b) => dataObj(b, RevisionDetail.fromJson));
  Future<void> restore(int id, int v) => http.call('/posts/$id/revisions/$v/restore', method: 'POST');
}

final dailyStatsProvider = FutureProvider.autoDispose.family<List<DayStat>, int>(
  (ref, id) => ref.watch(storyRepositoryProvider).daily(id),
);
final revisionsProvider = FutureProvider.autoDispose.family<List<Revision>, int>(
  (ref, id) => ref.watch(storyRepositoryProvider).revisions(id),
);
