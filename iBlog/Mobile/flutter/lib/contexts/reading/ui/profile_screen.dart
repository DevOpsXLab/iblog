import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/format.dart';
import '../../../shared/http/page.dart';
import '../../../shared/providers.dart';
import '../../../shared/ui/auth_guard.dart';
import '../../../shared/ui/paged_list.dart';
import '../../../shared/ui/theme.dart';
import '../../../shared/ui/widgets.dart';
import '../../account/infrastructure/account_security_repository.dart';
import '../../collections/domain/collections.dart';
import '../../collections/infrastructure/collections_repository.dart';
import '../../engagement/ui/report_sheet.dart';
import '../../identity/application/session.dart';
import '../domain/post.dart';
import '../infrastructure/reading_repository.dart';
import 'article_screen.dart';
import 'post_card.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key, required this.username});
  final String username;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(profileProvider(username));
    return switch (async) {
      AsyncData(value: final p) => _Profile(p),
      AsyncError(:final error) => Scaffold(appBar: AppBar(), body: ErrorView(error, onRetry: () => ref.invalidate(profileProvider(username)))),
      _ => Scaffold(appBar: AppBar(), body: loader),
    };
  }
}

class _Profile extends ConsumerWidget {
  const _Profile(this.p);
  final Profile p;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final me = ref.watch(meProvider).value;
    final mine = me?.username == p.username;
    final sec = ref.read(accountSecurityRepositoryProvider);
    final repo = ref.read(collectionsRepositoryProvider);

    Future<void> act(Future<void> Function() f, String done) async {
      try {
        await f();
        ref.invalidate(profileProvider(p.username));
        if (context.mounted) toast(context, done);
      } catch (e) {
        if (context.mounted) toastError(context, e);
      }
    }

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Avatar(name: p.name, url: p.avatarUrl, size: 72),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              Text('@${p.username}', style: TextStyle(color: c.muted)),
            ]),
          ),
        ]),
        if (p.bio.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(p.bio)),
        const SizedBox(height: 12),
        Wrap(runSpacing: 4, children: [
          _Count(p.posts, 'stories'),
          _Count(p.followers, 'followers', onTap: () => _people(context, ref, p.username, followers: true)),
          _Count(p.following, 'following', onTap: () => _people(context, ref, p.username, followers: false)),
        ]),
        const SizedBox(height: 12),
        if (mine)
          OutlinedButton(onPressed: () => context.push('/me/settings'), child: const Text('Edit profile'))
        else
          Row(children: [
            FollowButton(username: p.username, following: p.isFollowing),
            const SizedBox(width: 8),
            IconButton.outlined(
              tooltip: p.isSubscribed ? 'Stop email updates' : 'Get an email when they publish',
              icon: Icon(p.isSubscribed ? Icons.mark_email_read : Icons.mail_outline),
              onPressed: () => requireAuth(context, ref, () => act(
                    () => sec.subscribe(p.username, !p.isSubscribed),
                    p.isSubscribed ? 'Unsubscribed.' : 'You will get an email when ${p.name} publishes.',
                  )),
            ),
          ]),
      ]),
    );

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(p.name),
          actions: [
            if (!mine && ref.watch(signedInProvider))
              PopupMenuButton<String>(
                onSelected: (v) async {
                  switch (v) {
                    case 'mute':
                      await act(() => sec.mute(p.username, true), 'Muted ${p.name}.');
                    case 'block':
                      if (await confirm(context, 'Block ${p.name}?', ok: 'Block', danger: true)) {
                        await act(() => sec.block(p.username, true), 'Blocked ${p.name}.');
                      }
                    case 'hide':
                      await act(() => sec.hide('author', p.username), 'You will see fewer stories from ${p.name}.');
                    case 'report':
                      if (context.mounted) await showReportSheet(context, 'user', p.id);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'hide', child: Text('Show fewer stories')),
                  PopupMenuItem(value: 'mute', child: Text('Mute')),
                  PopupMenuItem(value: 'block', child: Text('Block')),
                  PopupMenuItem(value: 'report', child: Text('Report')),
                ],
              ),
          ],
        ),
        body: NestedScrollView(
          headerSliverBuilder: (_, _) => [
            SliverToBoxAdapter(child: header),
            if (p.pinnedPostId != 0) SliverToBoxAdapter(child: _Pinned(p.pinnedPostId)),
            const SliverToBoxAdapter(child: TabBar(tabs: [Tab(text: 'Stories'), Tab(text: 'Lists'), Tab(text: 'Series')])),
          ],
          body: TabBarView(children: [
            FeedList(UserFeed(p.username)),
            PagedList<ReadingList>(
              load: (r) => repo.listsOf(p.username, r),
              empty: 'No public lists.',
              itemBuilder: (ctx, l, _) => ListTile(
                title: Text(l.name),
                subtitle: Text('${l.posts} stories'),
                onTap: () => ctx.push('/lists/${l.slug}'),
              ),
            ),
            AsyncView(
              ref.watch(seriesOfUserProvider(p.username)),
              data: (list) => list.isEmpty
                  ? const EmptyView('No series.')
                  : ListView(children: [
                      for (final s in list)
                        ListTile(
                          title: Text(s.title),
                          subtitle: Text('${s.parts} parts'),
                          onTap: () => context.push('/series/${s.slug}'),
                        ),
                    ]),
            ),
          ]),
        ),
      ),
    );
  }

  void _people(BuildContext context, WidgetRef ref, String u, {required bool followers}) {
    final sec = ref.read(accountSecurityRepositoryProvider);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.7,
        child: PagedList<UserSummary>(
          load: (PageRequest r) => followers ? sec.followers(u, r) : sec.following(u, r),
          empty: followers ? 'No followers yet.' : 'Not following anyone yet.',
          itemBuilder: (c2, x, _) => ListTile(
            leading: Avatar(name: x.name, url: x.avatarUrl),
            title: Text(x.name),
            subtitle: Text('@${x.username}'),
            onTap: () {
              Navigator.pop(ctx);
              context.push('/@${x.username}');
            },
          ),
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.n, this.label, {this.onTap});
  final int n;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(right: 20),
          child: RichText(
            text: TextSpan(style: TextStyle(color: context.c.muted), children: [
              TextSpan(text: compact(n), style: TextStyle(color: context.c.fg, fontWeight: FontWeight.w700)),
              TextSpan(text: ' $label'),
            ]),
          ),
        ),
      );
}

class _Pinned extends ConsumerWidget {
  const _Pinned(this.id);
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final post = ref.watch(postByIdProvider(id)).value;
    if (post == null) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionTitle('Pinned'),
      PostCard(post),
    ]);
  }
}
