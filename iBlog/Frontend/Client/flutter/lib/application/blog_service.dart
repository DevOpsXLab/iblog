import '../domain/blog_repository.dart';
import '../domain/category.dart';
import '../domain/comment.dart';
import '../domain/post.dart';

class BlogService {
  final BlogRepository repo;
  const BlogService(this.repo);

  Future<List<Post>> listPosts(PostFilter f) => f.onlyCategory ? repo.postsByCategory(f.categoryId) : repo.posts(f);
  Future<Post> getPost(int id) => repo.post(id);
  Future<Post> likePost(int id) => repo.like(id);
  Future<List<Comment>> listComments(int postId) => repo.comments(postId);
  Future<List<Tag>> listTags() => repo.tags();
  Future<List<Category>> listCategories() => repo.categories();

  Future<Comment?> addComment(int postId, String author, String text) async {
    if (text.trim().isEmpty) return null;
    return repo.addComment(postId, author, text);
  }
}
