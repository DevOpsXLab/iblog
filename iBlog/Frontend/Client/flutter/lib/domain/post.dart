class Post {
  final int id;
  final String title, body, author;
  final int? categoryId;
  final List<String> tags;
  final int likes;
  final DateTime createdAt;

  const Post({
    required this.id,
    required this.title,
    required this.body,
    required this.author,
    required this.categoryId,
    required this.tags,
    required this.likes,
    required this.createdAt,
  });

  String get excerpt => body.length > 160 ? '${body.substring(0, 160)}…' : body;

  factory Post.fromJson(Map<String, dynamic> j) => Post(
        id: j['id'],
        title: j['title'],
        body: j['body'],
        author: j['author'],
        categoryId: j['category_id'],
        tags: List<String>.from(j['tags'] ?? const []),
        likes: j['likes'],
        createdAt: DateTime.parse(j['created_at']),
      );
}

class Tag {
  final String name;
  final int count;
  const Tag(this.name, this.count);

  factory Tag.fromJson(Map<String, dynamic> j) => Tag(j['name'], j['count']);
}

class PostFilter {
  final String q, tag;
  final int categoryId;
  const PostFilter({this.q = '', this.tag = '', this.categoryId = 0});

  PostFilter copyWith({String? q, String? tag, int? categoryId}) =>
      PostFilter(q: q ?? this.q, tag: tag ?? this.tag, categoryId: categoryId ?? this.categoryId);

  bool get onlyCategory => categoryId != 0 && q.isEmpty && tag.isEmpty;
}
