import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/ui/paged_list.dart';
import '../../../shared/ui/theme.dart';
import '../../../shared/ui/widgets.dart';
import '../../identity/application/session.dart';
import '../../reading/domain/post.dart';
import '../../reading/infrastructure/reading_repository.dart';
import '../../reading/ui/post_card.dart';
import '../infrastructure/collections_repository.dart';
import 'list_form.dart';

class ListScreen extends ConsumerStatefulWidget {
  const ListScreen({super.key, required this.slug});
  final String slug;
  @override
  ConsumerState<ListScreen> createState() => _ListScreenState();
}

class _ListScreenState extends ConsumerState<ListScreen> {
  int gen = 0;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(listProvider(widget.slug));
    final me = ref.watch(meProvider).value;
    final repo = ref.read(collectionsRepositoryProvider);
    return AsyncView(
      async,
      onRetry: () => ref.invalidate(listProvider(widget.slug)),
      data: (l) {
        final mine = me != null && me.id == l.userId;
        return Scaffold(
          appBar: AppBar(
            title: Text(l.name),
            actions: [
              if (mine)
                PopupMenuButton<String>(
                  onSelected: (v) async {
                    try {
                      if (v == 'edit') {
                        final input = await showListForm(context, initial: l);
                        if (input == null) return;
                        await repo.updateList(l.slug, input.name, input.description, input.private);
                        ref.invalidate(listProvider(widget.slug));
                      } else if (await confirm(context, 'Delete “${l.name}”?', ok: 'Delete', danger: true)) {
                        await repo.removeList(l.slug);
                        if (context.mounted) context.pop();
                      }
                    } catch (e) {
                      if (context.mounted) toastError(context, e);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
            ],
          ),
          body: PagedList<Post>(
            key: ValueKey(gen),
            load: (r) => ref.read(readingRepositoryProvider).feed(ListFeed(l.slug), r),
            empty: 'This list is empty.',
            header: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (l.description.isNotEmpty) Text(l.description),
                const SizedBox(height: 4),
                Text('${l.owner.isNotEmpty ? 'by ${l.owner} · ' : ''}${l.posts} stories${l.private ? ' · private' : ''}',
                    style: TextStyle(color: context.c.muted, fontSize: 13)),
              ]),
            ),
            itemBuilder: (_, p, _) => PostCard(
              p,
              trailing: mine
                  ? IconButton(
                      tooltip: 'Remove from list',
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () async {
                        try {
                          await repo.setListPost(l.slug, p.id, false);
                          setState(() => gen++);
                        } catch (e) {
                          if (context.mounted) toastError(context, e);
                        }
                      },
                    )
                  : null,
            ),
          ),
        );
      },
    );
  }
}
