import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/blog_repository.dart';
import '../domain/category.dart';
import '../domain/comment.dart';
import '../domain/post.dart';

class HttpBlogRepository implements BlogRepository {
  final String baseUrl;
  final http.Client client;
  HttpBlogRepository(this.baseUrl, [http.Client? client]) : client = client ?? http.Client();

  Future<dynamic> _req(String path, {String method = 'GET', Object? data}) async {
    final uri = Uri.parse('$baseUrl/api$path');
    final r = method == 'POST'
        ? await client.post(uri,
            headers: data != null ? {'Content-Type': 'application/json'} : null,
            body: data != null ? jsonEncode(data) : null)
        : await client.get(uri);
    if (r.statusCode >= 400) throw Exception(r.body);
    return r.statusCode == 204 ? null : jsonDecode(utf8.decode(r.bodyBytes));
  }

  List<T> _list<T>(dynamic v, T Function(Map<String, dynamic>) f) =>
      (v as List? ?? const []).map((e) => f(e as Map<String, dynamic>)).toList();

  @override
  Future<List<Post>> posts(PostFilter f) async {
    final params = {
      if (f.q.isNotEmpty) 'q': f.q,
      if (f.tag.isNotEmpty) 'tag': f.tag,
      if (f.categoryId != 0) 'category': '${f.categoryId}',
    };
    return _list(await _req('/posts?${Uri(queryParameters: params).query}'), Post.fromJson);
  }

  @override
  Future<List<Post>> postsByCategory(int id) async => _list(await _req('/categories/$id/posts'), Post.fromJson);

  @override
  Future<Post> post(int id) async => Post.fromJson(await _req('/posts/$id'));

  @override
  Future<Post> like(int id) async => Post.fromJson(await _req('/posts/$id/like', method: 'POST'));

  @override
  Future<List<Comment>> comments(int postId) async => _list(await _req('/posts/$postId/comments'), Comment.fromJson);

  @override
  Future<Comment> addComment(int postId, String author, String text) async =>
      Comment.fromJson(await _req('/posts/$postId/comments', method: 'POST', data: {'author': author, 'text': text}));

  @override
  Future<List<Tag>> tags() async => _list(await _req('/tags'), Tag.fromJson);

  @override
  Future<List<Category>> categories() async => _list(await _req('/categories'), Category.fromJson);
}
