import 'package:flutter/material.dart';

import '../application/blog_service.dart';
import '../domain/comment.dart';
import '../domain/post.dart';
import 'format.dart';

class PostPage extends StatefulWidget {
  final BlogService service;
  final int id;
  const PostPage({super.key, required this.service, required this.id});

  @override
  State<PostPage> createState() => _PostPageState();
}

class _PostPageState extends State<PostPage> {
  Post? post;
  List<Comment> comments = [];
  final author = TextEditingController(), text = TextEditingController();

  BlogService get svc => widget.service;

  @override
  void initState() {
    super.initState();
    svc.getPost(widget.id).then((v) => setState(() => post = v), onError: (_) {
      if (mounted) Navigator.pop(context);
    });
    svc.listComments(widget.id).then((v) => setState(() => comments = v));
  }

  @override
  void dispose() {
    author.dispose();
    text.dispose();
    super.dispose();
  }

  Future<void> like() async {
    final v = await svc.likePost(widget.id);
    setState(() => post = v);
  }

  Future<void> comment() async {
    final c = await svc.addComment(widget.id, author.text, text.text);
    if (c == null) return;
    setState(() => comments = [...comments, c]);
    text.clear();
  }

  @override
  Widget build(BuildContext context) {
    final p = post;
    final theme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(p?.title ?? 'Loading...')),
      body: p == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              Text(p.title, style: theme.headlineSmall),
              Text('${p.author} · ${fmt(p.createdAt)}', style: const TextStyle(color: Colors.grey)),
              Wrap(spacing: 6, children: [for (final t in p.tags) Text('#$t')]),
              const SizedBox(height: 12),
              Text(p.body),
              const SizedBox(height: 12),
              Align(alignment: Alignment.centerLeft, child: FilledButton(onPressed: like, child: Text('♥ ${p.likes}'))),
              const Divider(height: 32),
              Text('Comments (${comments.length})', style: theme.titleMedium),
              for (final c in comments)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('${c.author}  ·  ${fmt(c.createdAt)}', style: const TextStyle(fontSize: 13)),
                  subtitle: Text(c.text),
                ),
              TextField(controller: author, decoration: const InputDecoration(hintText: 'Your name')),
              TextField(controller: text, decoration: const InputDecoration(hintText: 'Write a comment...'), maxLines: 3),
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerLeft, child: FilledButton(onPressed: comment, child: const Text('Comment'))),
            ]),
    );
  }
}
