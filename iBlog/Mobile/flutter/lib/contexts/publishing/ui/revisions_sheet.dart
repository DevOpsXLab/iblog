import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/format.dart';
import '../../../shared/providers.dart';
import '../../../shared/ui/theme.dart';
import '../../../shared/ui/widgets.dart';
import '../../reading/infrastructure/reading_repository.dart';
import '../domain/story.dart';
import '../infrastructure/story_repository.dart';

final _revisionProvider = FutureProvider.autoDispose.family<RevisionDetail, (int, int)>(
  (ref, k) => ref.watch(storyRepositoryProvider).revision(k.$1, k.$2),
);

Future<void> showRevisions(BuildContext context, int postId) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => SizedBox(height: MediaQuery.sizeOf(context).height * 0.85, child: _Revisions(postId)),
    );

class _Revisions extends ConsumerStatefulWidget {
  const _Revisions(this.postId);
  final int postId;
  @override
  ConsumerState<_Revisions> createState() => _RevisionsState();
}

class _RevisionsState extends ConsumerState<_Revisions> {
  int? version;

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(langProvider);
    if (version != null) return _Detail(widget.postId, version!, onBack: () => setState(() => version = null));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text('Revision history', style: Theme.of(context).textTheme.titleMedium)),
      Expanded(
        child: AsyncView(
          ref.watch(revisionsProvider(widget.postId)),
          data: (list) => list.isEmpty
              ? const EmptyView('No earlier versions yet.')
              : ListView(children: [
                  for (final r in list)
                    ListTile(
                      title: Text('v${r.version} · ${r.title}'),
                      subtitle: Text('${r.editor.isNotEmpty ? '${r.editor} · ' : ''}${ago(r.createdAt, lang)}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => setState(() => version = r.version),
                    ),
                ]),
        ),
      ),
    ]);
  }
}

class _Detail extends ConsumerWidget {
  const _Detail(this.postId, this.version, {required this.onBack});
  final int postId, version;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    Widget diff(List<DiffOp> ops) => Text.rich(TextSpan(children: [
          for (final o in ops)
            TextSpan(
              text: o.text,
              style: switch (o.op) {
                '+' => TextStyle(backgroundColor: Colors.green.withValues(alpha: 0.25)),
                '-' => TextStyle(backgroundColor: c.danger.withValues(alpha: 0.25), decoration: TextDecoration.lineThrough),
                _ => null,
              },
            ),
        ]));
    return AsyncView(
      ref.watch(_revisionProvider((postId, version))),
      data: (d) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          IconButton(icon: const Icon(Icons.arrow_back), onPressed: onBack),
          Expanded(child: Text('Version $version · +${d.added} −${d.removed}', style: Theme.of(context).textTheme.titleMedium)),
        ]),
        Expanded(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Text('Compared with the current text. Green is in the current version, red only in this one.', style: TextStyle(color: c.muted, fontSize: 12)),
            const SizedBox(height: 12),
            DefaultTextStyle.merge(style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700), child: diff(d.title)),
            if (d.subtitle.isNotEmpty) diff(d.subtitle),
            const SizedBox(height: 12),
            diff(d.body),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: BusyButton(
            label: 'Restore this version',
            onPressed: () async {
              if (!await confirm(context, 'Restore version $version?', body: 'The current text is kept as a new revision.', ok: 'Restore')) return;
              await ref.read(storyRepositoryProvider).restore(postId, version);
              ref.invalidate(postByIdProvider(postId));
              ref.invalidate(revisionsProvider(postId));
              if (!context.mounted) return;
              Navigator.pop(context);
              toast(context, 'Restored.');
              context.pushReplacement('/p/$postId/edit');
            },
          ),
        ),
      ]),
    );
  }
}
