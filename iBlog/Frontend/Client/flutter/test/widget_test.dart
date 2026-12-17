import 'package:client_flutter/domain/post.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('filter onlyCategory', () {
    expect(const PostFilter(categoryId: 2).onlyCategory, true);
    expect(const PostFilter(categoryId: 2, q: 'x').onlyCategory, false);
  });
  test('post excerpt', () {
    final p = Post.fromJson({
      'id': 1, 'title': 't', 'body': 'a' * 200, 'author': 'me',
      'category_id': null, 'tags': ['go'], 'likes': 0, 'created_at': '2026-01-02T03:04:00Z',
    });
    expect(p.excerpt.length, 161);
  });
}
