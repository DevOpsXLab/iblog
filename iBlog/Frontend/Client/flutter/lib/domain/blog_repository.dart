import 'category.dart';
import 'comment.dart';
import 'post.dart';

abstract interface class BlogRepository {
  Future<List<Post>> posts(PostFilter filter);
  Future<List<Post>> postsByCategory(int categoryId);
  Future<Post> post(int id);
  Future<Post> like(int id);
  Future<List<Comment>> comments(int postId);
  Future<Comment> addComment(int postId, String author, String text);
  Future<List<Tag>> tags();
  Future<List<Category>> categories();
}
