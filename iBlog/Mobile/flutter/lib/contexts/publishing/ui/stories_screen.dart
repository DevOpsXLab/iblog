import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/providers.dart';
import '../../../shared/ui/paged_list.dart';
import '../../../shared/ui/widgets.dart';
import '../../collections/infrastructure/collections_repository.dart';
import '../../collections/ui/series_screen.dart';
import '../../identity/application/session.dart';
import '../../reading/domain/post.dart';
import '../../reading/infrastructure/reading_repository.dart';
import '../../reading/ui/post_card.dart';
import '../infrastructure/story_repository.dart';

/// The writer's own stories by status, with edit, pin, delete, import and series.
class StoriesScreen extends ConsumerStatefulWidget {
  const StoriesScreen({super.key});
  @override
  ConsumerState<StoriesScreen> createState() => _StoriesScreenState();
}

class _StoriesScreenState extends ConsumerState<StoriesScreen> {
  int gen = 0;

  StoryRepository get repo => ref.read(storyRepositoryProvider);

  Future<void> _act(Future<void> Function() f, [String? done]) async {
    try {
      await f();
      setState(() => gen++);
      if (done != null && mounted) toast(context, done);
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  Future<void> _import() async {
    final url = await prompt(context, 'Import a story from a URL', hint: 'https://…');
    if (url == null || url.trim().isEmpty) return;
    try {
      final p = await repo.importUrl(url);
      if (mounted) context.push('/p/${p.id}/edit');
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  Future<void> _newSeries() async {
    final input = await showSeriesForm(context);
    if (input == null) return;
    try {
      final s = await ref.read(collectionsRepositoryProvider).createSeries(input.title, input.description);
      if (mounted) context.push('/series/${s.slug}');
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  Widget _list(String status) {
    final reading = ref.read(readingRepositoryProvider);
    return PagedList<Post>(
      key: ValueKey((status, gen)),
      load: (r) => reading.feed(MineFeed(status), r),
      empty: switch (status) {
        'draft' => 'No drafts.',
        'scheduled' => 'Nothing scheduled.',
        _ => 'You have not published anything yet.',
      },
      itemBuilder: (ctx, p, _) => PostCard(
        p,
        onTap: status == 'published' ? null : () => ctx.push('/p/${p.id}/edit'),
        trailing: PopupMenuButton<String>(
          onSelected: (v) async {
            switch (v) {
              case 'edit':
                await ctx.push('/p/${p.id}/edit');
                setState(() => gen++);
              case 'pin':
                await _act(() => repo.pin(p.id), 'Pinned to your profile.');
              case 'unpin':
                await _act(() => repo.pin(null), 'Unpinned.');
              case 'delete':
                if (await confirm(context, 'Delete “${p.title}”?', ok: 'Delete', danger: true)) {
                  await _act(() => repo.remove(p.id), 'Deleted.');
                }
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'edit', child: Text('Edit')),
            if (status == 'published') const PopupMenuItem(value: 'pin', child: Text('Pin to profile')),
            if (status == 'published') const PopupMenuItem(value: 'unpin', child: Text('Unpin')),
            const PopupMenuItem(value: 'delete', child: Text('Delete')),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(tProvider);
    final me = ref.watch(meProvider).value;
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(t('nav.stories')),
          actions: [
            PopupMenuButton<String>(
              onSelected: (v) => v == 'import' ? _import() : _newSeries(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'import', child: Text('Import from URL')),
                PopupMenuItem(value: 'series', child: Text('New series')),
              ],
            ),
          ],
          bottom: const TabBar(isScrollable: true, tabs: [Tab(text: 'Published'), Tab(text: 'Drafts'), Tab(text: 'Scheduled'), Tab(text: 'Series')]),
        ),
        floatingActionButton: FloatingActionButton(onPressed: () => context.push('/new-story'), child: const Icon(Icons.edit)),
        body: TabBarView(children: [
          _list('published'),
          _list('draft'),
          _list('scheduled'),
          me == null
              ? loader
              : AsyncView(
                  ref.watch(seriesOfUserProvider(me.username)),
                  onRetry: () => ref.invalidate(seriesOfUserProvider(me.username)),
                  data: (list) => list.isEmpty
                      ? const EmptyView('Group related stories into a series from the menu above.')
                      : ListView(children: [
                          for (final s in list)
                            ListTile(
                              title: Text(s.title),
                              subtitle: Text('${s.parts} parts'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async {
                                await context.push('/series/${s.slug}');
                                ref.invalidate(seriesOfUserProvider(me.username));
                              },
                            ),
                        ]),
                ),
        ]),
      ),
    );
  }
}
