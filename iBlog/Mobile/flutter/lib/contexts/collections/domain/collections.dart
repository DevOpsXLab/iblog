import '../../../shared/http/page.dart';

class ReadingList {
  const ReadingList({
    required this.id,
    required this.slug,
    required this.name,
    this.description = '',
    this.private = false,
    this.owner = '',
    this.userId = 0,
    this.posts = 0,
    this.contains,
  });

  factory ReadingList.fromJson(Map<String, dynamic> j) => ReadingList(
        id: asInt(j['id']),
        slug: asStr(j['slug']),
        name: asStr(j['name']),
        description: asStr(j['description']),
        private: asBool(j['private']),
        owner: asStr(j['owner']),
        userId: asInt(j['user_id']),
        posts: asInt(j['posts']),
        contains: j['contains'] is bool ? j['contains'] as bool : null,
      );

  final int id;
  final String slug, name, description;
  final bool private;
  final String owner;
  final int userId, posts;

  /// Set when listed with `post_id`: whether that post is in this list.
  final bool? contains;
}

String? validateListName(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return 'Give your list a name';
  if (t.length > 60) return 'At most 60 characters';
  return null;
}

class Part {
  const Part({required this.position, required this.postId, required this.title, required this.slug, this.status = 'published'});

  factory Part.fromJson(Map<String, dynamic> j) => Part(
        position: asInt(j['position']),
        postId: asInt(j['post_id']),
        title: asStr(j['title']),
        slug: asStr(j['slug']),
        status: asStr(j['status'], 'published'),
      );

  final int position, postId;
  final String title, slug, status;
}

class Series {
  const Series({
    required this.id,
    required this.slug,
    required this.title,
    this.description = '',
    this.userId = 0,
    this.author = '',
    this.parts = 0,
    this.posts = const [],
  });

  factory Series.fromJson(Map<String, dynamic> j) => Series(
        id: asInt(j['id']),
        slug: asStr(j['slug']),
        title: asStr(j['title']),
        description: asStr(j['description']),
        userId: asInt(j['user_id']),
        author: asStr(j['author']),
        parts: asInt(j['parts']),
        posts: asList(j['posts'], Part.fromJson),
      );

  final int id;
  final String slug, title, description;
  final int userId;
  final String author;
  final int parts;
  final List<Part> posts;
}

/// GET /posts/{id}/series: where a post sits in its series.
class SeriesPlace {
  const SeriesPlace({this.series, this.position = 0, this.prev, this.next, this.parts = const []});

  factory SeriesPlace.fromJson(Map<String, dynamic> j) {
    final s = j['series'] is Map<String, dynamic> ? Series.fromJson(j['series']) : null;
    final own = asList(j['posts'], Part.fromJson);
    return SeriesPlace(
      series: s,
      position: asInt(j['position']),
      prev: j['prev'] is Map<String, dynamic> ? Part.fromJson(j['prev']) : null,
      next: j['next'] is Map<String, dynamic> ? Part.fromJson(j['next']) : null,
      parts: own.isNotEmpty ? own : (s?.posts ?? const []),
    );
  }

  final Series? series;
  final int position;
  final Part? prev, next;
  final List<Part> parts;
}

/// Moves item at `from` to `to` (reordering series parts).
List<T> move<T>(List<T> arr, int from, int to) {
  if (from == to || from < 0 || to < 0 || from >= arr.length || to >= arr.length) return arr;
  final out = [...arr];
  final x = out.removeAt(from);
  out.insert(to, x);
  return out;
}

class Highlight {
  const Highlight({this.id, required this.text, required this.start, required this.end, this.count});

  factory Highlight.fromJson(Map<String, dynamic> j) => Highlight(
        id: j['id'] == null ? null : asInt(j['id']),
        text: asStr(j['text']),
        start: asInt(j['start']),
        end: asInt(j['end']),
        count: j['count'] == null ? null : asInt(j['count']),
      );

  final int? id;
  final String text;
  final int start, end;
  final int? count;
}

/// Rune (code point) offsets of `selected` inside `body`, as the server
/// expects; null when the text isn't found verbatim. Whitespace runs in the
/// selection may differ from the Markdown source, so they are matched loosely.
({int start, int end})? runeRange(String body, String selected) {
  final sel = selected.trim();
  if (sel.isEmpty) return null;
  final pattern = sel.split(RegExp(r'\s+')).map(RegExp.escape).join(r'[\s*_`]+');
  final m = RegExp(pattern).firstMatch(body);
  if (m == null) return null;
  final start = body.substring(0, m.start).runes.length;
  return (start: start, end: start + m[0]!.runes.length);
}

class Publication {
  const Publication({
    required this.id,
    required this.slug,
    required this.name,
    this.description = '',
    this.avatarUrl = '',
    this.members = 0,
    this.posts = 0,
    this.myRole = '',
  });

  factory Publication.fromJson(Map<String, dynamic> j) {
    final role = asStr(j['my_role']);
    return Publication(
      id: asInt(j['id']),
      slug: asStr(j['slug']),
      name: asStr(j['name']),
      description: asStr(j['description']),
      avatarUrl: asStr(j['avatar_url']),
      members: asInt(j['members']),
      posts: asInt(j['posts']),
      myRole: const {'owner', 'editor', 'writer'}.contains(role) ? role : '',
    );
  }

  final int id;
  final String slug, name, description, avatarUrl;
  final int members, posts;

  /// owner | editor | writer | "" (not a member)
  final String myRole;
}

class Member {
  const Member({required this.userId, required this.username, this.displayName = '', this.avatarUrl = '', required this.role});

  factory Member.fromJson(Map<String, dynamic> j) => Member(
        userId: asInt(j['user_id']),
        username: asStr(j['username']),
        displayName: asStr(j['display_name']),
        avatarUrl: asStr(j['avatar_url']),
        role: asStr(j['role'], 'writer'),
      );

  final int userId;
  final String username, displayName, avatarUrl, role;
}

/// Owners manage editors and writers; editors manage writers.
bool canManage(String me, String target) =>
    me == 'owner' ? target != 'owner' : (me == 'editor' ? target == 'writer' : false);

String? validatePublicationSlug(String? v) =>
    RegExp(r'^[a-z0-9-]{3,40}$').hasMatch((v ?? '').trim()) ? null : '3–40 lowercase letters, digits or -';

String slugify(String s) {
  var out = s.toLowerCase().replaceAll(RegExp(r'[^\w\s-]'), '').trim();
  out = out.replaceAll(RegExp(r'[\s_]+'), '-').replaceAll(RegExp(r'-+'), '-');
  return out.length > 40 ? out.substring(0, 40) : out;
}
