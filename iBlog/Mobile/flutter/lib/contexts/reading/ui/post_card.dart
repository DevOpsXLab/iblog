import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/format.dart';
import '../../../shared/providers.dart';
import '../../../shared/ui/paged_list.dart';
import '../../../shared/ui/theme.dart';
import '../../../shared/ui/widgets.dart';
import '../domain/post.dart';
import '../infrastructure/reading_repository.dart';

class PostCard extends ConsumerWidget {
  const PostCard(this.post, {super.key, this.trailing, this.onTap, this.showStatus = false});
  final Post post;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showStatus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final lang = ref.watch(langProvider);
    final p = post;
    final sub = p.subtitle.isNotEmpty ? p.subtitle : excerpt(p.body, 140);
    final meta = [
      if (showStatus) p.status,
      shortDate(p.publishedAt ?? p.publishAt ?? p.createdAt, lang),
      readTime(p.readingTime),
      if (p.claps > 0) '👏 ${compact(p.claps)}',
      if (p.commentsCount > 0) '💬 ${compact(p.commentsCount)}',
    ].where((s) => s.isNotEmpty).join(' · ');
    return InkWell(
      onTap: onTap ?? () => context.push(p.path),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (p.author.isNotEmpty)
                GestureDetector(
                  onTap: () => context.push('/@${p.author}'),
                  child: Text(p.author, style: TextStyle(color: c.muted, fontSize: 13, fontWeight: FontWeight.w500)),
                ),
              const SizedBox(height: 4),
              Text(p.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.fg, fontSize: 18, fontWeight: FontWeight.w700, height: 1.25)),
              if (sub.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted, fontSize: 14)),
              ],
              const SizedBox(height: 8),
              Text(meta, style: TextStyle(color: c.muted, fontSize: 12)),
            ]),
          ),
          if (p.coverUrl.isNotEmpty) ...[
            const SizedBox(width: 12),
            NetImage(p.coverUrl, width: 84, height: 64),
          ],
          ?trailing,
        ]),
      ),
    );
  }
}

/// Paged list of posts from a [FeedSource].
class FeedList extends ConsumerWidget {
  const FeedList(this.source, {super.key, this.header, this.empty = 'No stories yet.', this.shrinkWrap = false});
  final FeedSource source;
  final Widget? header;
  final String empty;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(readingRepositoryProvider);
    return PagedList<Post>(
      key: ValueKey((source.endpoint, ref.watch(tokenProvider)?.token)),
      load: (r) => repo.feed(source, r),
      header: header,
      empty: empty,
      shrinkWrap: shrinkWrap,
      itemBuilder: (_, p, _) => PostCard(p),
    );
  }
}
