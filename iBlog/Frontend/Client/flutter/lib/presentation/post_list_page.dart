import 'package:flutter/material.dart';

import '../application/blog_service.dart';
import '../domain/category.dart';
import '../domain/post.dart';
import 'format.dart';
import 'post_page.dart';

class PostListPage extends StatefulWidget {
  final BlogService service;
  const PostListPage({super.key, required this.service});

  @override
  State<PostListPage> createState() => _PostListPageState();
}

class _PostListPageState extends State<PostListPage> {
  List<Post> posts = [];
  List<Tag> tags = [];
  List<Category> cats = [];
  PostFilter filter = const PostFilter();

  BlogService get svc => widget.service;

  @override
  void initState() {
    super.initState();
    svc.listTags().then((v) => setState(() => tags = v));
    svc.listCategories().then((v) => setState(() => cats = v));
    load();
  }

  Future<void> load() async {
    final v = await svc.listPosts(filter);
    if (mounted) setState(() => posts = v);
  }

  void apply(PostFilter f) {
    setState(() => filter = f);
    load();
  }

  String? catName(int? id) => cats.where((c) => c.id == id).map((c) => c.name).firstOrNull;

  Widget chip(String label, bool active, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(label: Text(label), selected: active, onSelected: (_) => onTap()),
      );

  Widget row(List<Widget> children) =>
      SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: children));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My Blog')),
        body: RefreshIndicator(
          onRefresh: load,
          child: ListView(padding: const EdgeInsets.all(12), children: [
            TextField(
              decoration: const InputDecoration(hintText: 'Search...', prefixIcon: Icon(Icons.search)),
              onChanged: (v) => apply(filter.copyWith(q: v)),
            ),
            const SizedBox(height: 8),
            row([
              chip('All categories', filter.categoryId == 0, () => apply(filter.copyWith(categoryId: 0))),
              for (final c in cats)
                chip('${c.name} (${c.count})', filter.categoryId == c.id, () => apply(filter.copyWith(categoryId: c.id))),
            ]),
            row([
              chip('all', filter.tag.isEmpty, () => apply(filter.copyWith(tag: ''))),
              for (final t in tags)
                chip('#${t.name} (${t.count})', filter.tag == t.name, () => apply(filter.copyWith(tag: t.name))),
            ]),
            if (posts.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No posts yet.')),
            for (final p in posts)
              Card(
                child: ListTile(
                  title: Text(p.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text([catName(p.categoryId), p.author, fmt(p.createdAt), '♥ ${p.likes}'].whereType<String>().join(' · ')),
                    const SizedBox(height: 4),
                    Text(p.excerpt),
                    Wrap(spacing: 6, children: [for (final t in p.tags) Text('#$t')]),
                  ]),
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => PostPage(service: svc, id: p.id)));
                    load();
                  },
                ),
              ),
          ]),
        ),
      );
}
