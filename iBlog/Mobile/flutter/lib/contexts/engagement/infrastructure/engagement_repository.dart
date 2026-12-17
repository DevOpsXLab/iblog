import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/http/client.dart';
import '../../../shared/providers.dart';
import '../../reading/domain/post.dart';
import '../domain/engagement.dart';

final engagementRepositoryProvider = Provider((ref) => EngagementRepository(ref.watch(httpProvider)));

String _e(String s) => Uri.encodeComponent(s);
String _on(bool on) => on ? 'POST' : 'DELETE';

class EngagementRepository {
  EngagementRepository(this.http);
  final HttpClient http;

  Future<Post> clap(int postId, int count) =>
      http.send('/posts/$postId/clap', 'POST', (b) => dataObj(b, Post.fromJson), body: {'count': count});

  Future<void> bookmark(int postId, bool on) => http.call('/posts/$postId/bookmark', method: _on(on));
  Future<void> follow(String username, bool on) => http.call('/users/${_e(username)}/follow', method: _on(on));

  Future<Paged<Comment>> comments(int postId, PageRequest r) =>
      http.get('/posts/$postId/comments', (b) => Paged.parse(b, Comment.fromJson), query: r.query);

  Future<Comment> comment(int postId, String text, {int? parentId}) => http.send(
        '/posts/$postId/comments',
        'POST',
        (b) => dataObj(b, Comment.fromJson),
        body: {'text': text.trim(), 'parent_id': ?parentId},
      );

  Future<Comment> editComment(int id, String text) =>
      http.send('/comments/$id', 'PUT', (b) => dataObj(b, Comment.fromJson), body: {'text': text.trim()});
  Future<void> deleteComment(int id) => http.call('/comments/$id', method: 'DELETE');
  Future<void> likeComment(int id, bool on) => http.call('/comments/$id/like', method: _on(on));

  /// target type: post | comment | user
  Future<void> report(String type, int id, String reason, String note) => http.call(
        '/reports',
        method: 'POST',
        body: {'target_type': type, 'target_id': id, 'reason': reason, 'note': note.trim()},
      );

  /// Single-use 30s ticket for the notification event stream.
  Future<String> streamTicket() =>
      http.send('/me/stream-ticket', 'POST', (b) => asStr(asMap(dataOf(b))['ticket']));

  Future<({Paged<AppNotification> page, int unread})> notifications(PageRequest r) => http.get(
        '/me/notifications',
        (b) => (
          page: Paged.parse(b, AppNotification.fromJson),
          unread: asInt(asMap(b is Map ? b['meta'] : null)['unread']),
        ),
        query: r.query,
      );

  Future<void> markAllRead() => http.call('/me/notifications/read', method: 'POST', body: {'all': true});

  Future<String> upload(String path) => http.upload(path);
}
