class Comment {
  final int id;
  final String author, text;
  final DateTime createdAt;
  const Comment(this.id, this.author, this.text, this.createdAt);

  factory Comment.fromJson(Map<String, dynamic> j) =>
      Comment(j['id'], j['author'], j['text'], DateTime.parse(j['created_at']));
}
