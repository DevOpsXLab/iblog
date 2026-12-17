import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/providers.dart';
import '../../../shared/ui/theme.dart';
import '../../../shared/ui/widgets.dart';
import '../../engagement/infrastructure/engagement_repository.dart';
import '../domain/post.dart';
import '../infrastructure/reading_repository.dart';
import 'post_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(tProvider);
    final signedIn = ref.watch(signedInProvider);
    final tabs = signedIn
        ? [(t('feed.forYou'), const ForYouFeed()), (t('feed.following'), const FollowingFeed()), (t('feed.latest'), const LatestFeed())]
        : [(t('feed.latest'), const LatestFeed())];
    return DefaultTabController(
      key: ValueKey(signedIn),
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('iBlog', style: TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            if (!signedIn)
              TextButton(onPressed: () => context.push('/auth/login'), child: Text(t('nav.signIn'))),
          ],
          bottom: tabs.length > 1
              ? TabBar(tabs: [for (final (label, _) in tabs) Tab(text: label)], isScrollable: false)
              : null,
        ),
        body: TabBarView(children: [
          for (final (_, src) in tabs)
            FeedList(src, header: src is LatestFeed ? const _TrendingStrip() : (src is ForYouFeed ? const _Suggestions() : null)),
        ]),
      ),
    );
  }
}

class _TrendingStrip extends ConsumerWidget {
  const _TrendingStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trending = ref.watch(trendingProvider).value ?? const [];
    if (trending.isEmpty) return const SizedBox.shrink();
    final c = context.c;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionTitle('Trending'),
      SizedBox(
        height: 96,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: trending.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (_, i) {
            final p = trending[i];
            return InkWell(
              onTap: () => context.push(p.path),
              child: Container(
                width: 240,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(12)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${(i + 1).toString().padLeft(2, '0')} ',
                      style: TextStyle(color: c.accent, fontSize: 22, fontWeight: FontWeight.w800)),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.author, style: TextStyle(color: c.muted, fontSize: 12)),
                      Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                    ]),
                  ),
                ]),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 8),
      const Divider(),
    ]);
  }
}

class _Suggestions extends ConsumerWidget {
  const _Suggestions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(suggestionsProvider).value ?? const [];
    if (list.isEmpty) return const SizedBox.shrink();
    return Column(children: [
      const SectionTitle('Who to follow'),
      for (final u in list)
        ListTile(
          leading: Avatar(name: u.name, url: u.avatarUrl),
          title: Text(u.name),
          subtitle: Text('@${u.username}'),
          onTap: () => context.push('/@${u.username}'),
          trailing: OutlinedButton(
            onPressed: () async {
              try {
                await ref.read(engagementRepositoryProvider).follow(u.username, true);
                ref.invalidate(suggestionsProvider);
              } catch (e) {
                if (context.mounted) toastError(context, e);
              }
            },
            child: const Text('Follow'),
          ),
        ),
      const Divider(),
    ]);
  }
}
