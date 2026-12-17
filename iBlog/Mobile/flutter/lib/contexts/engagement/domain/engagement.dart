import '../../../shared/http/page.dart';

/// A reader can give a post at most 50 claps (server rule).
const clapMax = 50;

/// Claps actually added when `n` more are requested.
({int claps, int myClaps, int added}) addClaps(int claps, int myClaps, int n) {
  final room = clapMax - myClaps;
  final added = n < 0 ? 0 : (n > room ? (room < 0 ? 0 : room) : n);
  return (claps: claps + added, myClaps: myClaps + added, added: added);
}

class Comment {
  const Comment({
    required this.id,
    required this.postId,
    this.parentId = 0,
    this.userId = 0,
    this.author = '',
    required this.text,
    required this.createdAt,
    this.editedAt,
    this.likes = 0,
    this.liked = false,
  });

  factory Comment.fromJson(Map<String, dynamic> j) => Comment(
        id: asInt(j['id']),
        postId: asInt(j['post_id']),
        parentId: asInt(j['parent_id']),
        userId: asInt(j['user_id']),
        author: asStr(j['author']),
        text: asStr(j['text']),
        createdAt: asStr(j['created_at']),
        editedAt: asStrOrNull(j['edited_at']),
        likes: asInt(j['likes']),
        liked: asBool(j['liked']),
      );

  final int id, postId, parentId, userId;
  final String author, text, createdAt;
  final String? editedAt;
  final int likes;
  final bool liked;
}

class CommentNode {
  CommentNode(this.comment);
  final Comment comment;
  final replies = <CommentNode>[];
}

/// Nests replies under their parent; replies whose parent is missing become top level.
List<CommentNode> threadComments(List<Comment> list) {
  final sorted = [...list]..sort((a, b) {
      final c = a.createdAt.compareTo(b.createdAt);
      return c != 0 ? c : a.id - b.id;
    });
  final nodes = {for (final c in sorted) c.id: CommentNode(c)};
  final roots = <CommentNode>[];
  for (final c in sorted) {
    final parent = c.parentId != 0 ? nodes[c.parentId] : null;
    if (parent != null) {
      parent.replies.add(nodes[c.id]!);
    } else {
      roots.add(nodes[c.id]!);
    }
  }
  return roots;
}

String? validateComment(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return 'Write something';
  if (t.length > 5000) return 'At most 5000 characters';
  return null;
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    this.actor = 'Someone',
    this.postId = 0,
    this.commentId = 0,
    this.readAt,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: asInt(j['id']),
        type: asStr(j['type']),
        actor: asStr(j['actor'], 'Someone'),
        postId: asInt(j['post_id']),
        commentId: asInt(j['comment_id']),
        readAt: asStrOrNull(j['read_at']),
        createdAt: asStr(j['created_at']),
      );

  final int id;
  final String type, actor;
  final int postId, commentId;
  final String? readAt;
  final String createdAt;

  bool get unread => readAt == null || readAt!.isEmpty;
}

const _verbs = {
  'follow': 'followed you',
  'like': 'sparked your story',
  'comment': 'responded to your story',
  'reply': 'replied to your response',
  'comment_like': 'liked your response',
  'new_post': 'published a new story',
  'mention': 'mentioned you',
};

String describeNotification(AppNotification n) =>
    '${n.actor.isEmpty ? 'Someone' : n.actor} ${_verbs[n.type] ?? 'interacted with you'}';

const reportReasons = {
  'spam': 'Spam',
  'abuse': 'Abusive or hateful',
  'harassment': 'Harassment',
  'off_topic': 'Off topic',
  'other': 'Something else',
};

/// POST /reports: note is required for "other" (server rule).
String? validateReport(String reason, String note) {
  if (note.trim().length > 1000) return 'At most 1000 characters';
  if (reason == 'other' && note.trim().isEmpty) return "Tell us what's wrong";
  return null;
}

/// Reconnect delay for live streams: doubles per failure from 2s, capped at 60s.
const firstDelay = Duration(seconds: 2);
Duration nextDelay(Duration prev) {
  final ms = (prev.inMilliseconds < 1000 ? 1000 : prev.inMilliseconds) * 2;
  return Duration(milliseconds: ms > 60000 ? 60000 : ms);
}
