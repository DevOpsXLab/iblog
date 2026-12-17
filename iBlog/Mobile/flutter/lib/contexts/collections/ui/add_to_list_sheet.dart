import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/http/page.dart';
import '../../../shared/ui/widgets.dart';
import '../domain/collections.dart';
import '../infrastructure/collections_repository.dart';
import 'list_form.dart';

final _listsForPostProvider = FutureProvider.autoDispose.family<List<ReadingList>, int>(
  (ref, postId) async => (await ref.watch(collectionsRepositoryProvider).myLists(const PageRequest(limit: 100), postId: postId)).items,
);

/// Toggle a post in the reader's lists, or start a new list with it.
Future<void> showAddToList(BuildContext context, int postId) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _AddToList(postId),
    );

class _AddToList extends ConsumerWidget {
  const _AddToList(this.postId);
  final int postId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(collectionsRepositoryProvider);
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: Column(children: [
          ListTile(
            title: Text('Save to list', style: Theme.of(context).textTheme.titleMedium),
            trailing: TextButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('New list'),
              onPressed: () async {
                final input = await showListForm(context);
                if (input == null) return;
                try {
                  final l = await repo.createList(input.name, input.description, input.private);
                  await repo.setListPost(l.slug, postId, true);
                  ref.invalidate(_listsForPostProvider(postId));
                } catch (e) {
                  if (context.mounted) toastError(context, e);
                }
              },
            ),
          ),
          Expanded(
            child: AsyncView(
              ref.watch(_listsForPostProvider(postId)),
              data: (lists) => lists.isEmpty
                  ? const EmptyView('No lists yet.')
                  : ListView(children: [
                      for (final l in lists)
                        CheckboxListTile(
                          value: l.contains ?? false,
                          title: Text(l.name),
                          subtitle: Text('${l.posts} stories${l.private ? ' · private' : ''}'),
                          onChanged: (v) async {
                            try {
                              await repo.setListPost(l.slug, postId, v ?? false);
                              ref.invalidate(_listsForPostProvider(postId));
                            } catch (e) {
                              if (context.mounted) toastError(context, e);
                            }
                          },
                        ),
                    ]),
            ),
          ),
        ]),
      ),
    );
  }
}
