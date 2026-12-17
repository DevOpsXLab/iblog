import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/env.dart';
import '../../../shared/format.dart';
import '../../../shared/http/page.dart';
import '../../../shared/providers.dart';
import '../../../shared/ui/auth_guard.dart';
import '../../../shared/ui/theme.dart';
import '../../../shared/ui/widgets.dart';
import '../../identity/application/session.dart';
import '../application/realtime.dart';
import '../domain/engagement.dart';
import '../infrastructure/engagement_repository.dart';
import 'report_sheet.dart';

/// All responses of a post, loaded in full and threaded. Live while open.
final commentsProvider = FutureProvider.autoDispose.family<List<Comment>, int>((ref, postId) async {
  final repo = ref.watch(engagementRepositoryProvider);
  final all = <Comment>[];
  PageRequest? req = const PageRequest(limit: 100);
  for (var i = 0; req != null && i < 20; i++) {
    final p = await repo.comments(postId, req);
    all.addAll(p.items);
    req = p.items.isEmpty ? null : nextPageRequest(p.meta, 100);
  }
  return all;
});

Future<void> showComments(BuildContext context, int postId) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        maxChildSize: 1,
        builder: (_, scroll) => _Comments(postId, scroll),
      ),
    );

class _Comments extends ConsumerStatefulWidget {
  const _Comments(this.postId, this.scroll);
  final int postId;
  final ScrollController scroll;

  @override
  ConsumerState<_Comments> createState() => _CommentsState();
}

class _CommentsState extends ConsumerState<_Comments> {
  final input = TextEditingController();
  Comment? replyTo;
  Comment? editing;
  EventStream? live;

  @override
  void initState() {
    super.initState();
    live = EventStream(
      () async => '$apiBase/posts/${widget.postId}/comments/stream',
      () => ref.invalidate(commentsProvider(widget.postId)),
    );
  }

  @override
  void dispose() {
    live?.dispose();
    input.dispose();
    super.dispose();
  }

  EngagementRepository get repo => ref.read(engagementRepositoryProvider);

  Future<void> send() async {
    final err = validateComment(input.text);
    if (err != null) {
      toast(context, err, error: true);
      return;
    }
    if (editing != null) {
      await repo.editComment(editing!.id, input.text);
    } else {
      await repo.comment(widget.postId, input.text, parentId: replyTo?.id);
    }
    input.clear();
    setState(() {
      replyTo = null;
      editing = null;
    });
    ref.invalidate(commentsProvider(widget.postId));
  }

  Future<void> act(Future<void> Function() f) async {
    try {
      await f();
      ref.invalidate(commentsProvider(widget.postId));
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(commentsProvider(widget.postId));
    final me = ref.watch(meProvider).value;
    final signedIn = ref.watch(signedInProvider);
    final lang = ref.watch(langProvider);
    final c = context.c;

    Widget node(CommentNode n, int depth) {
      final cm = n.comment;
      final mine = me != null && me.id == cm.userId;
      return Padding(
        padding: EdgeInsets.only(left: depth == 0 ? 0 : 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ListTile(
            contentPadding: const EdgeInsets.only(left: 16, right: 4),
            leading: Avatar(name: cm.author, size: 30),
            title: Row(children: [
              GestureDetector(
                onTap: () => context.push('/@${cm.author}'),
                child: Text(cm.author, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              ),
              Text('  ${ago(cm.createdAt, lang)}${cm.editedAt != null ? ' · edited' : ''}',
                  style: TextStyle(color: c.muted, fontSize: 12)),
            ]),
            subtitle: Padding(padding: const EdgeInsets.only(top: 4), child: Text(cm.text, style: TextStyle(color: c.fg))),
            trailing: PopupMenuButton<String>(
              onSelected: (v) async {
                switch (v) {
                  case 'reply':
                    requireAuth(context, ref, () => setState(() {
                          replyTo = cm;
                          editing = null;
                        }));
                  case 'edit':
                    setState(() {
                      editing = cm;
                      replyTo = null;
                      input.text = cm.text;
                    });
                  case 'delete':
                    if (await confirm(context, 'Delete this response?', ok: 'Delete', danger: true)) {
                      await act(() => repo.deleteComment(cm.id));
                    }
                  case 'report':
                    if (context.mounted) requireAuth(context, ref, () => showReportSheet(context, 'comment', cm.id));
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'reply', child: Text('Reply')),
                if (mine) const PopupMenuItem(value: 'edit', child: Text('Edit')),
                if (mine) const PopupMenuItem(value: 'delete', child: Text('Delete')),
                if (!mine) const PopupMenuItem(value: 'report', child: Text('Report')),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 60),
            child: TextButton.icon(
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              onPressed: () => requireAuth(context, ref, () => act(() => repo.likeComment(cm.id, !cm.liked))),
              icon: Icon(cm.liked ? Icons.favorite : Icons.favorite_border, size: 16, color: cm.liked ? c.danger : c.muted),
              label: Text('${cm.likes}', style: TextStyle(color: c.muted)),
            ),
          ),
          for (final r in n.replies) node(r, depth + 1),
        ]),
      );
    }

    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          Text('Responses${async.hasValue ? ' (${async.value!.length})' : ''}', style: Theme.of(context).textTheme.titleMedium),
        ]),
      ),
      Expanded(
        child: AsyncView(
          async,
          onRetry: () => ref.invalidate(commentsProvider(widget.postId)),
          data: (list) {
            if (list.isEmpty) return const EmptyView('No responses yet. Be the first.', icon: Icons.chat_bubble_outline);
            final roots = threadComments(list);
            return ListView(controller: widget.scroll, children: [for (final n in roots) node(n, 0)]);
          },
        ),
      ),
      const Divider(),
      SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, 8, 8, 8 + MediaQuery.viewInsetsOf(context).bottom),
          child: !signedIn
              ? FilledButton(
                  onPressed: () => requireAuth(context, ref, () {}),
                  child: const Text('Sign in to respond'),
                )
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (replyTo != null || editing != null)
                    Row(children: [
                      Expanded(
                        child: Text(editing != null ? 'Editing your response' : 'Replying to ${replyTo!.author}',
                            style: TextStyle(color: c.muted, fontSize: 12)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 16),
                        onPressed: () => setState(() {
                          replyTo = null;
                          if (editing != null) input.clear();
                          editing = null;
                        }),
                      ),
                    ]),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: input,
                        minLines: 1,
                        maxLines: 5,
                        maxLength: 5000,
                        decoration: const InputDecoration(hintText: 'What are your thoughts?', counterText: ''),
                      ),
                    ),
                    const SizedBox(width: 8),
                    BusyButton(label: editing != null ? 'Save' : 'Respond', onPressed: send),
                  ]),
                ]),
        ),
      ),
    ]);
  }
}
