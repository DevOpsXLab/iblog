import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/http/page.dart';
import '../../../shared/ui/theme.dart';
import '../../../shared/ui/widgets.dart';
import '../../identity/application/session.dart';
import '../../reading/domain/post.dart';
import '../../reading/infrastructure/reading_repository.dart';
import '../domain/collections.dart';
import '../infrastructure/collections_repository.dart';

typedef SeriesInput = ({String title, String description});

/// Create or edit a series; null when cancelled.
Future<SeriesInput?> showSeriesForm(BuildContext context, {Series? initial}) {
  final title = TextEditingController(text: initial?.title);
  final desc = TextEditingController(text: initial?.description);
  final form = GlobalKey<FormState>();
  return showDialog<SeriesInput>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(initial == null ? 'New series' : 'Edit series'),
      content: Form(
        key: form,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextFormField(
            controller: title,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Title'),
            validator: (v) {
              final t = (v ?? '').trim();
              if (t.isEmpty) return 'Give your series a title';
              return t.length > 120 ? 'At most 120 characters' : null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: desc,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Description'),
            validator: (v) => (v ?? '').trim().length > 500 ? 'At most 500 characters' : null,
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            if (form.currentState!.validate()) Navigator.pop(ctx, (title: title.text, description: desc.text));
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

class SeriesScreen extends ConsumerStatefulWidget {
  const SeriesScreen({super.key, required this.slug});
  final String slug;
  @override
  ConsumerState<SeriesScreen> createState() => _SeriesScreenState();
}

class _SeriesScreenState extends ConsumerState<SeriesScreen> {
  List<Part>? order;

  CollectionsRepository get repo => ref.read(collectionsRepositoryProvider);

  Future<void> _save(Series s, List<Part> parts) async {
    try {
      await repo.setSeriesPosts(s.slug, [for (final p in parts) p.postId]);
      setState(() => order = null);
      ref.invalidate(seriesProvider(widget.slug));
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  /// Pick one of the author's published stories to append.
  Future<void> _add(Series s, List<Part> parts) async {
    final me = ref.read(meProvider).value;
    if (me == null) return;
    final page = await ref.read(readingRepositoryProvider).feed(const MineFeed('published'), const PageRequest(limit: 100));
    final have = {for (final p in parts) p.postId};
    final candidates = page.items.where((p) => !have.contains(p.id)).toList();
    if (!mounted) return;
    final picked = await showModalBottomSheet<Post>(
      context: context,
      builder: (ctx) => candidates.isEmpty
          ? const EmptyView('All your published stories are already in this series.')
          : ListView(children: [
              for (final p in candidates) ListTile(title: Text(p.title), onTap: () => Navigator.pop(ctx, p)),
            ]),
    );
    if (picked == null) return;
    await _save(s, [...parts, Part(position: parts.length + 1, postId: picked.id, title: picked.title, slug: picked.slug)]);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider).value;
    final c = context.c;
    return AsyncView(
      ref.watch(seriesProvider(widget.slug)),
      onRetry: () => ref.invalidate(seriesProvider(widget.slug)),
      data: (s) {
        final mine = me != null && me.id == s.userId;
        final parts = order ?? s.posts;
        return Scaffold(
          appBar: AppBar(
            title: Text(s.title),
            actions: [
              if (mine)
                PopupMenuButton<String>(
                  onSelected: (v) async {
                    try {
                      switch (v) {
                        case 'add':
                          await _add(s, parts);
                        case 'edit':
                          final input = await showSeriesForm(context, initial: s);
                          if (input == null) return;
                          await repo.updateSeries(s.slug, input.title, input.description);
                          ref.invalidate(seriesProvider(widget.slug));
                        case 'delete':
                          if (await confirm(context, 'Delete this series?', body: 'The stories stay published.', ok: 'Delete', danger: true)) {
                            await repo.removeSeries(s.slug);
                            if (context.mounted) context.pop();
                          }
                      }
                    } catch (e) {
                      if (context.mounted) toastError(context, e);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'add', child: Text('Add a story')),
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
            ],
          ),
          floatingActionButton: order == null
              ? null
              : FloatingActionButton.extended(onPressed: () => _save(s, order!), icon: const Icon(Icons.check), label: const Text('Save order')),
          body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (s.description.isNotEmpty) Text(s.description),
                const SizedBox(height: 4),
                InkWell(
                  onTap: s.author.isEmpty ? null : () => context.push('/@${s.author}'),
                  child: Text('${s.author.isNotEmpty ? 'by ${s.author} · ' : ''}${parts.length} parts', style: TextStyle(color: c.muted)),
                ),
              ]),
            ),
            const Divider(),
            Expanded(
              child: parts.isEmpty
                  ? const EmptyView('No parts yet.')
                  : ReorderableListView.builder(
                      buildDefaultDragHandles: mine,
                      itemCount: parts.length,
                      onReorderItem: (from, to) => setState(() => order = move(parts, from, to)),
                      itemBuilder: (_, i) {
                        final p = parts[i];
                        return ListTile(
                          key: ValueKey(p.postId),
                          leading: CircleAvatar(radius: 14, child: Text('${i + 1}', style: const TextStyle(fontSize: 12))),
                          title: Text(p.title),
                          subtitle: p.status == 'published' ? null : Text(p.status),
                          onTap: () => context.push('/p/${p.slug}'),
                          trailing: mine
                              ? IconButton(
                                  tooltip: 'Remove from series',
                                  icon: const Icon(Icons.remove_circle_outline),
                                  onPressed: () => _save(s, [...parts]..removeAt(i)),
                                )
                              : null,
                        );
                      },
                    ),
            ),
          ]),
        );
      },
    );
  }
}
