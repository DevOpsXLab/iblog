import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../shared/analytics.dart';
import '../../../shared/env.dart';
import '../../../shared/format.dart';
import '../../../shared/providers.dart';
import '../../../shared/ui/auth_guard.dart';
import '../../../shared/ui/theme.dart';
import '../../../shared/ui/widgets.dart';
import '../../account/infrastructure/account_security_repository.dart';
import '../../collections/domain/collections.dart';
import '../../collections/infrastructure/collections_repository.dart';
import '../../collections/ui/add_to_list_sheet.dart';
import '../../engagement/domain/engagement.dart';
import '../../engagement/infrastructure/engagement_repository.dart';
import '../../engagement/ui/comments_sheet.dart';
import '../../engagement/ui/report_sheet.dart';
import '../../identity/application/session.dart';
import '../../preferences/ui/reading_panel.dart';
import '../domain/post.dart';
import '../infrastructure/reading_repository.dart';
import 'article_body.dart';
import 'post_card.dart';

class ArticleScreen extends ConsumerWidget {
  const ArticleScreen({super.key, required String this.slug}) : id = null;
  const ArticleScreen.byId(int this.id, {super.key}) : slug = null;
  final String? slug;
  final int? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = slug != null
        ? ref.watch(postBySlugProvider(slug!))
        : ref.watch(postByIdProvider(id!));
    return switch (async) {
      AsyncData(:final value) => _Article(value, key: ValueKey(value.id)),
      AsyncError(:final error) => Scaffold(
        appBar: AppBar(),
        body: ErrorView(
          error,
          onRetry: () => slug != null
              ? ref.invalidate(postBySlugProvider(slug!))
              : ref.invalidate(postByIdProvider(id!)),
        ),
      ),
      _ => Scaffold(appBar: AppBar(), body: loader),
    };
  }
}

class _Article extends ConsumerStatefulWidget {
  const _Article(this.initial, {super.key});
  final Post initial;

  @override
  ConsumerState<_Article> createState() => _ArticleState();
}

class _ArticleState extends ConsumerState<_Article> {
  late Post post = widget.initial;
  final scroll = ScrollController();
  final opened = DateTime.now();
  bool readSent = false;
  int pendingClaps = 0;
  Timer? clapTimer;
  String selected = '';
  late final EngagementRepository engagement = ref.read(
    engagementRepositoryProvider,
  );
  late final Analytics analytics = ref.read(analyticsProvider);

  @override
  void initState() {
    super.initState();
    engagement;
    analytics;
    ref.read(readingRepositoryProvider).view(post.id);
    scroll.addListener(_progress);
  }

  @override
  void dispose() {
    _flushClaps();
    final secs = DateTime.now().difference(opened).inSeconds;
    if (secs >= 5) analytics.readTime(post.id, secs);
    scroll.dispose();
    super.dispose();
  }

  /// Counts a read once the reader gets through 90% of the story.
  void _progress() {
    if (readSent || !scroll.hasClients) return;
    final m = scroll.position;
    if (m.maxScrollExtent <= 0) return;
    final p = (m.pixels / m.maxScrollExtent).clamp(0.0, 1.0);
    if (p >= 0.9) {
      readSent = true;
      ref.read(readingRepositoryProvider).read(post.id, p);
    }
  }

  /// Taps add claps locally at once; the server gets them in one batch.
  void _clap() {
    final r = addClaps(post.claps, post.myClaps, 1);
    if (r.added == 0) {
      toast(context, 'You have given the maximum $clapMax claps.');
      return;
    }
    HapticFeedback.lightImpact();
    setState(() => post = post.copyWith(claps: r.claps, myClaps: r.myClaps));
    pendingClaps += r.added;
    clapTimer?.cancel();
    clapTimer = Timer(const Duration(milliseconds: 700), _flushClaps);
  }

  void _flushClaps() {
    clapTimer?.cancel();
    final n = pendingClaps;
    if (n == 0) return;
    pendingClaps = 0;
    engagement
        .clap(post.id, n)
        .then(
          (p) {
            if (mounted) {
              setState(
                () => post = post.copyWith(claps: p.claps, myClaps: p.myClaps),
              );
            }
          },
          onError: (Object e) {
            if (mounted) toastError(context, e);
          },
        );
  }

  Future<void> _bookmark() async {
    final on = !post.bookmarked;
    setState(() => post = post.copyWith(bookmarked: on));
    try {
      await ref.read(engagementRepositoryProvider).bookmark(post.id, on);
    } catch (e) {
      if (!mounted) return;
      setState(() => post = post.copyWith(bookmarked: !on));
      toastError(context, e);
    }
  }

  void _share() {
    final url = '$webOrigin${post.path}';
    SharePlus.instance.share(
      ShareParams(text: '${post.title}\n$url', subject: post.title),
    );
  }

  Future<void> _highlight() async {
    final r = runeRange(post.body, selected);
    if (r == null) {
      toast(
        context,
        'Select text inside one paragraph to highlight it.',
        error: true,
      );
      return;
    }
    try {
      await ref
          .read(collectionsRepositoryProvider)
          .addHighlight(post.id, r.start, r.end);
      ref.invalidate(highlightsProvider(post.id));
      if (mounted) toast(context, 'Highlighted');
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  Future<void> _menu(String v) async {
    final sec = ref.read(accountSecurityRepositoryProvider);
    try {
      switch (v) {
        case 'list':
          await showAddToList(context, post.id);
        case 'edit':
          await context.push('/p/${post.id}/edit');
          ref.invalidate(postBySlugProvider(post.slug));
        case 'report':
          await showReportSheet(context, 'post', post.id);
        case 'hide':
          await sec.hide('post', '${post.id}');
          if (mounted) toast(context, 'Story hidden from your feeds.');
        case 'hideAuthor':
          await sec.hide('author', post.author);
          if (mounted) {
            toast(context, 'You will see fewer stories from ${post.author}.');
          }
        case 'mute':
          await sec.mute(post.author, true);
          if (mounted) toast(context, 'Muted ${post.author}.');
        case 'block':
          if (await confirm(
            context,
            'Block ${post.author}?',
            body: 'They will not be able to follow you or respond to your stories.',
            ok: 'Block',
            danger: true,
          )) {
            await sec.block(post.author, true);
            if (mounted) toast(context, 'Blocked ${post.author}.');
          }
        case 'reading':
          showReadingPanel(context);
      }
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final prefs = ref.watch(readingPrefsProvider);
    final me = ref.watch(meProvider).value;
    final lang = ref.watch(langProvider);
    final mine = me != null && me.id == post.userId;
    final focus = prefs.focus;

    final body = SelectionArea(
      onSelectionChanged: (s) => selected = s?.plainText ?? '',
      contextMenuBuilder: (ctx, state) =>
          AdaptiveTextSelectionToolbar.buttonItems(
            anchors: state.contextMenuAnchors,
            buttonItems: [
              ...state.contextMenuButtonItems,
              ContextMenuButtonItem(
                label: 'Highlight',
                onPressed: () {
                  state.hideToolbar();
                  requireAuth(context, ref, _highlight);
                },
              ),
            ],
          ),
      child: ArticleBody(post.body),
    );

    return Scaffold(
      appBar: focus
          ? null
          : AppBar(
              actions: [
                IconButton(
                  icon: const Icon(Icons.text_fields),
                  tooltip: 'Reading settings',
                  onPressed: () => showReadingPanel(context),
                ),
                PopupMenuButton<String>(
                  onSelected: (v) => v == 'reading'
                      ? _menu(v)
                      : requireAuth(context, ref, () => _menu(v)),
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'list',
                      child: Text('Save to list'),
                    ),
                    if (mine)
                      const PopupMenuItem(
                        value: 'edit',
                        child: Text('Edit story'),
                      ),
                    if (!mine) ...[
                      const PopupMenuItem(
                        value: 'hide',
                        child: Text('Hide this story'),
                      ),
                      if (post.author.isNotEmpty) ...[
                        const PopupMenuItem(
                          value: 'hideAuthor',
                          child: Text('Show fewer from this author'),
                        ),
                        const PopupMenuItem(
                          value: 'mute',
                          child: Text('Mute author'),
                        ),
                        const PopupMenuItem(
                          value: 'block',
                          child: Text('Block author'),
                        ),
                      ],
                      const PopupMenuItem(
                        value: 'report',
                        child: Text('Report story'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
      body: SafeArea(
        top: focus,
        child: Stack(
          children: [
            ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
              children: [
                Text(
                  post.title,
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                    color: c.fg,
                  ),
                ),
                if (post.subtitle.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    post.subtitle,
                    style: TextStyle(
                      fontSize: 19,
                      color: c.muted,
                      height: 1.35,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (!focus) _AuthorRow(post: post, mine: mine),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    [
                      readTime(post.readingTime),
                      shortDate(post.publishedAt ?? post.createdAt, lang),
                      if (post.views > 0) '${compact(post.views)} views',
                    ].where((s) => s.isNotEmpty).join(' · '),
                    style: TextStyle(color: c.muted, fontSize: 13),
                  ),
                ),
                if (post.coverUrl.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  NetImage(post.coverUrl, fit: BoxFit.cover, radius: 10),
                ],
                const SizedBox(height: 16),
                body,
                const SizedBox(height: 24),
                if (post.tags.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in post.tags)
                        ActionChip(
                          label: Text(t),
                          onPressed: () =>
                              context.push('/tag/${Uri.encodeComponent(t)}'),
                        ),
                    ],
                  ),
                if (!focus) ...[
                  _SeriesNav(post.id),
                  _Highlights(post.id),
                  _Related(post.id),
                ],
              ],
            ),
            if (focus)
              Positioned(
                top: 8,
                right: 8,
                child: IconButton.filledTonal(
                  tooltip: 'Exit focus mode',
                  icon: const Icon(Icons.fullscreen_exit),
                  onPressed: () => ref
                      .read(readingPrefsProvider.notifier)
                      .update((p) => p.copyWith(focus: false)),
                ),
              )
            else
              Positioned(
                left: 16,
                right: 16,
                bottom: 12,
                child: _ActionBar(
                  post: post,
                  onClap: () => requireAuth(context, ref, _clap),
                  onComments: () => showComments(context, post.id),
                  onBookmark: () => requireAuth(context, ref, _bookmark),
                  onShare: _share,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.post,
    required this.onClap,
    required this.onComments,
    required this.onBookmark,
    required this.onShare,
  });
  final Post post;
  final VoidCallback onClap, onComments, onBookmark, onShare;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: c.card,
      elevation: 3,
      borderRadius: BorderRadius.circular(28),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        // Scales down instead of overflowing on very narrow phones or large text.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton.icon(
                onPressed: onClap,
                icon: Icon(
                  post.myClaps > 0 ? Icons.back_hand : Icons.back_hand_outlined,
                  color: post.myClaps > 0 ? c.accent : c.muted,
                ),
                label: Text(compact(post.claps), style: TextStyle(color: c.fg)),
              ),
              TextButton.icon(
                onPressed: onComments,
                icon: Icon(Icons.chat_bubble_outline, color: c.muted),
                label: Text(
                  compact(post.commentsCount),
                  style: TextStyle(color: c.fg),
                ),
              ),
              IconButton(
                tooltip: 'Save',
                onPressed: onBookmark,
                icon: Icon(
                  post.bookmarked ? Icons.bookmark : Icons.bookmark_border,
                  color: post.bookmarked ? c.accent : c.muted,
                ),
              ),
              IconButton(
                tooltip: 'Share',
                onPressed: onShare,
                icon: Icon(Icons.ios_share, color: c.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AuthorRow extends ConsumerWidget {
  const _AuthorRow({required this.post, required this.mine});
  final Post post;
  final bool mine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (post.author.isEmpty) return const SizedBox.shrink();
    final profile = ref.watch(profileProvider(post.author)).value;
    final c = context.c;
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: () => context.push('/@${post.author}'),
            child: Row(
              children: [
                Avatar(
                  name: profile?.name ?? post.author,
                  url: profile?.avatarUrl ?? '',
                  size: 40,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile?.name ?? post.author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (profile != null)
                        Text(
                          '${compact(profile.followers)} followers',
                          style: TextStyle(color: c.muted, fontSize: 12),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        if (!mine && profile != null)
          FollowButton(
            username: profile.username,
            following: profile.isFollowing,
          ),
      ],
    );
  }
}

class FollowButton extends ConsumerWidget {
  const FollowButton({
    super.key,
    required this.username,
    required this.following,
  });
  final String username;
  final bool following;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> toggle() async {
      try {
        await ref
            .read(engagementRepositoryProvider)
            .follow(username, !following);
        ref.invalidate(profileProvider(username));
      } catch (e) {
        if (context.mounted) toastError(context, e);
      }
    }

    return following
        ? OutlinedButton(
            onPressed: () => requireAuth(context, ref, toggle),
            child: const Text('Following'),
          )
        : FilledButton(
            onPressed: () => requireAuth(context, ref, toggle),
            child: const Text('Follow'),
          );
  }
}

class _SeriesNav extends ConsumerWidget {
  const _SeriesNav(this.postId);
  final int postId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final place = ref.watch(seriesOfPostProvider(postId)).value;
    final s = place?.series;
    if (place == null || s == null) return const SizedBox.shrink();
    final c = context.c;
    Widget part(Part? p, String label, IconData icon) => Expanded(
      child: p == null
          ? const SizedBox.shrink()
          : TextButton.icon(
              onPressed: () => context.push('/p/${p.slug}'),
              icon: Icon(icon, size: 16),
              label: Text(
                '$label: ${p.title}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
    );
    return Container(
      margin: const EdgeInsets.only(top: 24),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => context.push('/series/${s.slug}'),
            child: Text(
              'Series · ${s.title}${place.position > 0 ? ' · part ${place.position} of ${place.parts.length}' : ''}',
              style: TextStyle(color: c.accent, fontWeight: FontWeight.w600),
            ),
          ),
          Row(
            children: [
              part(place.prev, 'Previous', Icons.arrow_back),
              part(place.next, 'Next', Icons.arrow_forward),
            ],
          ),
        ],
      ),
    );
  }
}

class _Highlights extends ConsumerWidget {
  const _Highlights(this.postId);
  final int postId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final h = ref.watch(highlightsProvider(postId)).value;
    if (h == null || (h.top.isEmpty && h.mine.isEmpty)) {
      return const SizedBox.shrink();
    }
    final c = context.c;
    Widget quote(Highlight x, {bool removable = false}) => Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.highlight.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '“${x.text}”',
              style: const TextStyle(fontStyle: FontStyle.italic),
            ),
          ),
          if (x.count != null && x.count! > 1)
            Text(' ${x.count}×', style: TextStyle(color: c.muted)),
          if (removable && x.id != null)
            IconButton(
              icon: const Icon(Icons.close, size: 16),
              onPressed: () async {
                try {
                  await ref
                      .read(collectionsRepositoryProvider)
                      .removeHighlight(x.id!);
                  ref.invalidate(highlightsProvider(postId));
                } catch (e) {
                  if (context.mounted) toastError(context, e);
                }
              },
            ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (h.top.isNotEmpty) ...[
          const SectionTitle('Top highlights'),
          for (final x in h.top) quote(x),
        ],
        if (h.mine.isNotEmpty) ...[
          const SectionTitle('Your highlights'),
          for (final x in h.mine) quote(x, removable: true),
        ],
      ],
    );
  }
}

class _Related extends ConsumerWidget {
  const _Related(this.postId);
  final int postId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(relatedProvider(postId)).value ?? const [];
    if (list.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('More to read'),
        for (final p in list) PostCard(p),
      ],
    );
  }
}
