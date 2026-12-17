import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/providers.dart';
import '../../../shared/ui/paged_list.dart';
import '../../../shared/ui/widgets.dart';
import '../../reading/domain/post.dart';
import '../../reading/ui/post_card.dart';
import '../domain/collections.dart';
import '../infrastructure/collections_repository.dart';
import 'list_form.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});
  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  int gen = 0;

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(tProvider);
    final repo = ref.read(collectionsRepositoryProvider);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(t('nav.library')),
          bottom: const TabBar(tabs: [Tab(text: 'Saved'), Tab(text: 'Lists')]),
        ),
        floatingActionButton: FloatingActionButton.extended(
          icon: const Icon(Icons.add),
          label: const Text('New list'),
          onPressed: () async {
            final input = await showListForm(context);
            if (input == null) return;
            try {
              await repo.createList(input.name, input.description, input.private);
              setState(() => gen++);
            } catch (e) {
              if (context.mounted) toastError(context, e);
            }
          },
        ),
        body: TabBarView(children: [
          const FeedList(BookmarksFeed(), empty: 'Tap the bookmark on a story to save it here.'),
          PagedList<ReadingList>(
            key: ValueKey(gen),
            load: repo.myLists,
            empty: 'No lists yet.',
            itemBuilder: (ctx, l, _) => ListTile(
              leading: Icon(l.private ? Icons.lock_outline : Icons.list_alt),
              title: Text(l.name),
              subtitle: Text('${l.posts} stories'),
              onTap: () async {
                await ctx.push('/lists/${l.slug}');
                if (mounted) setState(() => gen++);
              },
            ),
          ),
        ]),
      ),
    );
  }
}
