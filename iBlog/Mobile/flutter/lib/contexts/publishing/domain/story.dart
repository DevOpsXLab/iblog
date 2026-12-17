import 'dart:convert';

import '../../../shared/http/page.dart';

int _bytes(String s) => utf8.encode(s).length;

bool _okUrl(String u) => u.isEmpty || u.startsWith('/api/uploads/') || RegExp(r'^https?://', caseSensitive: false).hasMatch(u);

List<String> normTags(List<String> tags) {
  final out = <String>[];
  for (final t in tags) {
    final n = t.trim().toLowerCase();
    if (n.isNotEmpty && !out.contains(n)) out.add(n);
  }
  return out;
}

/// Editor state of a story. `status`: draft | published | scheduled.
class StoryForm {
  const StoryForm({
    this.title = '',
    this.subtitle = '',
    this.body = '',
    this.status = 'draft',
    this.publishAt,
    this.publicationId = 0,
    this.coverUrl = '',
    this.tags = const [],
  });

  final String title, subtitle, body, status;
  final DateTime? publishAt;
  final int publicationId;
  final String coverUrl;
  final List<String> tags;

  StoryForm copyWith({
    String? title,
    String? subtitle,
    String? body,
    String? status,
    DateTime? publishAt,
    bool clearPublishAt = false,
    int? publicationId,
    String? coverUrl,
    List<String>? tags,
  }) =>
      StoryForm(
        title: title ?? this.title,
        subtitle: subtitle ?? this.subtitle,
        body: body ?? this.body,
        status: status ?? this.status,
        publishAt: clearPublishAt ? null : (publishAt ?? this.publishAt),
        publicationId: publicationId ?? this.publicationId,
        coverUrl: coverUrl ?? this.coverUrl,
        tags: tags ?? this.tags,
      );

  /// Field -> message; empty when the form can be saved.
  Map<String, String> validate([DateTime? now]) {
    final e = <String, String>{};
    if (title.trim().isEmpty) {
      e['title'] = 'Give your story a title';
    } else if (_bytes(title.trim()) > 200) {
      e['title'] = 'Title is too long';
    }
    if (_bytes(subtitle.trim()) > 300) e['subtitle'] = 'Subtitle is too long';
    if (_bytes(body) > 100000) {
      e['body'] = 'Story is too long';
    } else if (status != 'draft' && body.trim().isEmpty) {
      e['body'] = 'Write something before publishing';
    }
    if (!_okUrl(coverUrl.trim())) e['coverUrl'] = 'Use an uploaded image or an http(s) URL';
    if (normTags(tags).length > 5) e['tags'] = 'Up to 5 topics';
    if (status == 'scheduled' && (publishAt == null || !publishAt!.isAfter(now ?? DateTime.now()))) {
      e['publishAt'] = 'Pick a time in the future';
    }
    return e;
  }

  Map<String, Object?> toDraft() => {
        'title': title.trim(),
        'subtitle': subtitle.trim(),
        'body': body,
        'status': status,
        'cover_url': coverUrl.trim(),
        'tags': normTags(tags),
        'publish_at': status == 'scheduled' ? publishAt?.toUtc().toIso8601String() : null,
        'publication_id': publicationId,
      };

  bool get hasContent => title.trim().isNotEmpty || body.trim().isNotEmpty || subtitle.trim().isNotEmpty;

  Map<String, Object?> toJson() => {
        'title': title,
        'subtitle': subtitle,
        'body': body,
        'status': status,
        'publishAt': publishAt?.toIso8601String() ?? '',
        'publicationId': publicationId,
        'coverUrl': coverUrl,
        'tags': tags,
      };

  static StoryForm fromJson(Map<String, dynamic> j) {
    final st = asStr(j['status'], 'draft');
    return StoryForm(
      title: asStr(j['title']),
      subtitle: asStr(j['subtitle']),
      body: asStr(j['body']),
      status: const {'draft', 'published', 'scheduled'}.contains(st) ? st : 'draft',
      publishAt: DateTime.tryParse(asStr(j['publishAt'])),
      publicationId: asInt(j['publicationId']),
      coverUrl: asStr(j['coverUrl']),
      tags: asStrings(j['tags']),
    );
  }
}

/// Crash-safe copy of an unsaved story kept on the device. Versioned so
/// future shape changes discard old copies instead of crashing.
const localDraftVersion = 1;

String draftKey(int? postId) => 'iblog.draft-${postId ?? 0}';

String serializeDraft(int postId, StoryForm form, [DateTime? now]) => jsonEncode({
      'v': localDraftVersion,
      'savedAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
      'postId': postId,
      'form': form.toJson(),
    });

/// Unknown versions and corrupt data yield null (treated as no draft).
({int postId, StoryForm form, String savedAt})? parseDraft(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  try {
    final j = jsonDecode(raw);
    if (j is! Map<String, dynamic> || j['v'] != localDraftVersion || j['form'] is! Map<String, dynamic>) return null;
    return (postId: asInt(j['postId']), form: StoryForm.fromJson(j['form']), savedAt: asStr(j['savedAt']));
  } catch (_) {
    return null;
  }
}

class Revision {
  const Revision({required this.id, required this.postId, required this.version, required this.title, this.subtitle = '', this.body, this.editor = '', this.createdAt = ''});

  factory Revision.fromJson(Map<String, dynamic> j) => Revision(
        id: asInt(j['id']),
        postId: asInt(j['post_id']),
        version: asInt(j['version']),
        title: asStr(j['title']),
        subtitle: asStr(j['subtitle']),
        body: asStrOrNull(j['body']),
        editor: asStr(j['editor']),
        createdAt: asStr(j['created_at']),
      );

  final int id, postId, version;
  final String title, subtitle;
  final String? body;
  final String editor, createdAt;
}

class DiffOp {
  const DiffOp(this.op, this.text);
  factory DiffOp.fromJson(Map<String, dynamic> j) => DiffOp(asStr(j['op'], '='), asStr(j['text']));

  /// "=", "+" or "-".
  final String op;
  final String text;
}

/// GET /posts/{id}/revisions/{version}: the revision plus a diff against the current text.
class RevisionDetail {
  const RevisionDetail(this.revision, this.title, this.subtitle, this.body, this.added, this.removed);

  factory RevisionDetail.fromJson(Map<String, dynamic> j) {
    final d = asMap(j['diff']);
    return RevisionDetail(
      Revision.fromJson(j),
      asList(d['title'], DiffOp.fromJson),
      asList(d['subtitle'], DiffOp.fromJson),
      asList(d['body'], DiffOp.fromJson),
      asInt(d['added']),
      asInt(d['removed']),
    );
  }

  final Revision revision;
  final List<DiffOp> title, subtitle, body;
  final int added, removed;
}

class PostStat {
  const PostStat({
    required this.postId,
    required this.title,
    required this.slug,
    this.status = '',
    this.views = 0,
    this.reads = 0,
    this.readRatio = 0,
    this.claps = 0,
    this.comments = 0,
    this.bookmarks = 0,
    this.highlights = 0,
  });

  factory PostStat.fromJson(Map<String, dynamic> j) => PostStat(
        postId: asInt(j['post_id']),
        title: asStr(j['title']),
        slug: asStr(j['slug']),
        status: asStr(j['status']),
        views: asInt(j['views']),
        reads: asInt(j['reads']),
        readRatio: asDouble(j['read_ratio']),
        claps: asInt(j['claps']),
        comments: asInt(j['comments']),
        bookmarks: asInt(j['bookmarks']),
        highlights: asInt(j['highlights']),
      );

  final int postId;
  final String title, slug, status;
  final int views, reads;
  final double readRatio;
  final int claps, comments, bookmarks, highlights;
}

typedef DayStat = ({String date, int views, int reads});

List<DayStat> parseDaily(Object? data) {
  final days = asMap(data)['days'];
  if (days is! List) return const [];
  return days
      .whereType<Map<String, dynamic>>()
      .map((d) => (date: asStr(d['date']), views: asInt(d['views']), reads: asInt(d['reads'])))
      .toList();
}

({int views, int reads, int claps, int comments}) totals(List<PostStat> rows) {
  var v = 0, r = 0, c = 0, m = 0;
  for (final s in rows) {
    v += s.views;
    r += s.reads;
    c += s.claps;
    m += s.comments;
  }
  return (views: v, reads: r, claps: c, comments: m);
}

/// Read ratio as a whole percentage; accepts 0–1 or 0–100 from the server.
String pct(double ratio) => '${(ratio <= 1 ? ratio * 100 : ratio).round()}%';
