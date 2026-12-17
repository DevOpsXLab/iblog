import 'package:flutter/material.dart';

import 'application/blog_service.dart';
import 'infrastructure/http_blog_repository.dart';
import 'presentation/post_list_page.dart';

// Android emulator: --dart-define=API_URL=http://10.0.2.2:8080
const apiUrl = String.fromEnvironment('API_URL', defaultValue: 'http://localhost:8080');

void main() => runApp(BlogApp(service: BlogService(HttpBlogRepository(apiUrl))));

class BlogApp extends StatelessWidget {
  final BlogService service;
  const BlogApp({super.key, required this.service});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'My Blog',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: Colors.indigo),
        home: PostListPage(service: service),
      );
}
