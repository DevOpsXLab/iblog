import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/format.dart';
import '../../../shared/providers.dart';
import '../../../shared/ui/paged_list.dart';
import '../../../shared/ui/theme.dart';
import '../../../shared/ui/widgets.dart';
import '../../engagement/domain/engagement.dart';
import '../../identity/application/session.dart';
import '../application/access.dart';
import '../domain/admin.dart';
import '../infrastructure/admin_repository.dart';

typedef _Tab = ({String label, IconData icon, List<String> needs, Widget Function() page});

final _tabs = <_Tab>[
  (label: 'Dashboard', icon: Icons.dashboard_outlined, needs: ['stats.read'], page: () => const _Dashboard()),
  (label: 'Reports', icon: Icons.flag_outlined, needs: ['report.moderate'], page: () => const _Reports()),
  (label: 'Comments', icon: Icons.forum_outlined, needs: ['comment.moderate'], page: () => const _Comments()),
  (label: 'Users', icon: Icons.people_outline, needs: ['user.read', 'user.ban'], page: () => const _Users()),
];

/// Admin app: only the sections the account's roles allow.
class AdminShell extends ConsumerStatefulWidget {
  const AdminShell({super.key});
  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final perms = ref.watch(adminAccessProvider).value ?? PermissionSet.none;
    final tabs = _tabs.where((t) => perms.canAny(t.needs)).toList();
    final me = ref.watch(meProvider).value;
    if (tabs.isEmpty) return const Scaffold(body: loader);
    final i = index.clamp(0, tabs.length - 1);
    final tab = tabs[i];
    return Scaffold(
      appBar: AppBar(
        title: Text('Admin · ${tab.label}'),
        actions: [
          IconButton(
            tooltip: 'Open the reader app',
            icon: const Icon(Icons.auto_stories_outlined),
            onPressed: () {
              ref.read(appModeProvider.notifier).set('client');
              context.go('/');
            },
          ),
          PopupMenuButton<String>(
            icon: me == null ? null : Avatar(name: me.name, url: me.avatarUrl, size: 30),
            onSelected: (_) => ref.read(sessionProvider).logout(),
            itemBuilder: (_) => [
              if (me != null) PopupMenuItem(enabled: false, child: Text('@${me.username}')),
              const PopupMenuItem(value: 'out', child: Text('Sign out')),
            ],
          ),
        ],
      ),
      body: KeyedSubtree(key: ValueKey(tab.label), child: tab.page()),
      bottomNavigationBar: tabs.length < 2
          ? null
          : NavigationBar(
              selectedIndex: i,
              onDestinationSelected: (v) => setState(() => index = v),
              destinations: [for (final t in tabs) NavigationDestination(icon: Icon(t.icon), label: t.label)],
            ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: context.c.card, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800))),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: context.c.muted, fontSize: 12)),
        ]),
      );
}

final _statsProvider = FutureProvider.autoDispose((ref) => ref.watch(adminRepositoryProvider).stats());
final _analyticsProvider = FutureProvider.autoDispose.family<ProductReport, int>((ref, d) => ref.watch(adminRepositoryProvider).analytics(d));

class _Dashboard extends ConsumerStatefulWidget {
  const _Dashboard();
  @override
  ConsumerState<_Dashboard> createState() => _DashboardState();
}

class _DashboardState extends ConsumerState<_Dashboard> {
  int days = 30;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    // Fixed tile height (not an aspect ratio) so large text never clips on narrow phones.
    Widget grid(List<Widget> tiles) => GridView(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            mainAxisExtent: 64 + 24 * MediaQuery.textScalerOf(context).scale(1),
          ),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: tiles,
        );
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(_statsProvider);
        ref.invalidate(_analyticsProvider(days));
      },
      child: ListView(padding: const EdgeInsets.all(16), children: [
        AsyncView(
          ref.watch(_statsProvider),
          data: (s) => grid([
            _Tile('Users', compact(s.users)),
            _Tile('Stories', compact(s.posts)),
            _Tile('Responses', compact(s.comments)),
            _Tile('Claps', compact(s.likes)),
          ]),
        ),
        const SizedBox(height: 16),
        SegmentedButton<int>(
          segments: const [ButtonSegment(value: 7, label: Text('7d')), ButtonSegment(value: 30, label: Text('30d')), ButtonSegment(value: 90, label: Text('90d'))],
          selected: {days},
          onSelectionChanged: (v) => setState(() => days = v.first),
        ),
        const SizedBox(height: 12),
        AsyncView(
          ref.watch(_analyticsProvider(days)),
          data: (r) {
            final maxDau = r.dau.fold<int>(1, (m, d) => d.count > m ? d.count : m);
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              grid([
                _Tile('WAU', compact(r.wau)),
                _Tile('MAU', compact(r.mau)),
                _Tile('Stickiness', '${r.stickiness}%'),
                _Tile('Avg read', readSeconds(r.avgReadSeconds)),
              ]),
              const SectionTitle('Daily active users'),
              SizedBox(
                height: 80,
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (final d in r.dau)
                    Expanded(
                      child: Tooltip(
                        message: '${d.day}: ${d.count}',
                        child: Container(margin: const EdgeInsets.symmetric(horizontal: 1), height: 80 * d.count / maxDau, color: c.accent),
                      ),
                    ),
                ]),
              ),
              const SectionTitle('Funnel'),
              for (final f in funnelRates(r.funnel))
                ListTile(dense: true, title: Text(f.step), trailing: Text('${f.count}${f.rate > 0 ? ' · ${f.rate}%' : ''}')),
              const SectionTitle('Retention'),
              Text('Cohort ${r.retention.cohort} · D1 ${(r.retention.d1 * 100).round()}% · D7 ${(r.retention.d7 * 100).round()}% · D30 ${(r.retention.d30 * 100).round()}%'),
              if (r.topPaths.isNotEmpty) ...[
                const SectionTitle('Top pages'),
                for (final p in r.topPaths.take(10)) ListTile(dense: true, title: Text(p.key), trailing: Text(compact(p.count))),
              ],
            ]);
          },
        ),
      ]),
    );
  }
}

class _Reports extends ConsumerStatefulWidget {
  const _Reports();
  @override
  ConsumerState<_Reports> createState() => _ReportsState();
}

class _ReportsState extends ConsumerState<_Reports> {
  String status = 'open';
  int gen = 0;

  Future<void> _decide(Report r) async {
    var remove = false;
    final decision = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ListTile(title: Text('Report #${r.id} · ${r.targetType} ${r.targetId}'), subtitle: Text('${r.reason}${r.note.isNotEmpty ? ' — ${r.note}' : ''}')),
            if (r.canRemoveContent('resolved'))
              CheckboxListTile(value: remove, title: Text('Also remove the ${r.targetType}'), onChanged: (v) => set(() => remove = v ?? false)),
            ListTile(leading: const Icon(Icons.check_circle_outline), title: const Text('Resolve'), onTap: () => Navigator.pop(ctx, 'resolved')),
            ListTile(leading: const Icon(Icons.do_not_disturb_alt), title: const Text('Dismiss'), onTap: () => Navigator.pop(ctx, 'dismissed')),
          ]),
        ),
      ),
    );
    if (decision == null) return;
    try {
      await ref.read(adminRepositoryProvider).decide(r, decision, remove);
      setState(() => gen++);
      if (mounted) toast(context, decision == 'resolved' ? 'Resolved.' : 'Dismissed.');
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(adminRepositoryProvider);
    final lang = ref.watch(langProvider);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(8),
        child: SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'open', label: Text('Open')),
            ButtonSegment(value: 'resolved', label: Text('Resolved')),
            ButtonSegment(value: 'dismissed', label: Text('Dismissed')),
            ButtonSegment(value: 'all', label: Text('All')),
          ],
          selected: {status},
          onSelectionChanged: (v) => setState(() => status = v.first),
        ),
      ),
      Expanded(
        child: PagedList<Report>(
          key: ValueKey((status, gen)),
          load: (p) => repo.reports(status, p),
          empty: 'No reports.',
          itemBuilder: (ctx, r, _) => ListTile(
            leading: Icon(switch (r.targetType) { 'comment' => Icons.chat_bubble_outline, 'user' => Icons.person_outline, _ => Icons.article_outlined }),
            title: Text('${r.reason} · ${r.targetType} #${r.targetId}${r.reports > 1 ? ' · ${r.reports} reports' : ''}'),
            subtitle: Text([if (r.note.isNotEmpty) r.note, 'by ${r.reporter}', ago(r.createdAt, lang), r.status].join(' · ')),
            onTap: r.canDecide ? () => _decide(r) : (r.targetType == 'post' ? () => ctx.push('/post/${r.targetId}') : null),
            trailing: r.targetType == 'post' ? IconButton(icon: const Icon(Icons.open_in_new), onPressed: () => ctx.push('/post/${r.targetId}')) : null,
          ),
        ),
      ),
    ]);
  }
}

class _Comments extends ConsumerStatefulWidget {
  const _Comments();
  @override
  ConsumerState<_Comments> createState() => _CommentsState();
}

class _CommentsState extends ConsumerState<_Comments> {
  @override
  Widget build(BuildContext context) {
    final repo = ref.read(adminRepositoryProvider);
    final lang = ref.watch(langProvider);
    return PagedList<Comment>(
      load: repo.comments,
      empty: 'No responses.',
      itemBuilder: (ctx, cm, list) => ListTile(
        title: Text(cm.text, maxLines: 3, overflow: TextOverflow.ellipsis),
        subtitle: Text('${cm.author.isEmpty ? 'Anonymous' : cm.author} · story #${cm.postId} · ${ago(cm.createdAt, lang)}'),
        onTap: () => ctx.push('/post/${cm.postId}'),
        trailing: IconButton(
          tooltip: 'Delete',
          icon: Icon(Icons.delete_outline, color: ctx.c.danger),
          onPressed: () async {
            if (!await confirm(ctx, 'Delete this response?', ok: 'Delete', danger: true)) return;
            try {
              await repo.deleteComment(cm.id);
              list.replace(cm, null);
            } catch (e) {
              if (ctx.mounted) toastError(ctx, e);
            }
          },
        ),
      ),
    );
  }
}

class _Users extends ConsumerStatefulWidget {
  const _Users();
  @override
  ConsumerState<_Users> createState() => _UsersState();
}

class _UsersState extends ConsumerState<_Users> {
  String q = '';
  bool bans = false;
  int gen = 0;

  Future<void> _manage(String username) async {
    final repo = ref.read(adminRepositoryProvider);
    final me = ref.read(meProvider).value;
    if (me?.username == username) {
      toast(context, 'You cannot sanction yourself.', error: true);
      return;
    }
    final current = await repo.ban(username);
    if (!mounted) return;
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _SanctionSheet(username: username, current: current),
    );
    if (changed == true) setState(() => gen++);
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(adminRepositoryProvider);
    final perms = ref.watch(adminAccessProvider).value ?? PermissionSet.none;
    final canBan = perms.can('user.ban');
    final lang = ref.watch(langProvider);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(8),
        child: Row(children: [
          Expanded(
            child: TextField(
              decoration: const InputDecoration(hintText: 'Search users', prefixIcon: Icon(Icons.search)),
              onSubmitted: (v) => setState(() => q = v.trim()),
            ),
          ),
          const SizedBox(width: 8),
          FilterChip(label: const Text('Sanctioned'), selected: bans, onSelected: (v) => setState(() => bans = v)),
        ]),
      ),
      Expanded(
        child: bans
            ? PagedList<Sanction>(
                key: ValueKey(('bans', gen)),
                load: repo.bans,
                empty: 'Nobody is banned or suspended.',
                itemBuilder: (_, s, _) => ListTile(
                  leading: Icon(s.kind == 'banned' ? Icons.block : Icons.timer_outlined, color: context.c.danger),
                  title: Text('@${s.username}'),
                  subtitle: Text('${s.kind}${s.until != null ? ' until ${shortDate(s.until, lang)}' : ''} · ${s.reason}'),
                  onTap: canBan ? () => _manage(s.username) : null,
                ),
              )
            : PagedList<AdminUser>(
                key: ValueKey((q, gen)),
                load: (p) => repo.users(q, p),
                empty: 'No users found.',
                itemBuilder: (ctx, u, _) => ListTile(
                  leading: Avatar(name: u.name, url: u.avatarUrl),
                  title: Text(u.name),
                  subtitle: Text(['@${u.username}', if (u.email.isNotEmpty) u.email, if (u.roles.isNotEmpty) u.roles.join(', ')].join(' · ')),
                  onTap: () => ctx.push('/@${u.username}'),
                  trailing: canBan ? IconButton(tooltip: 'Sanctions', icon: const Icon(Icons.gavel), onPressed: () => _manage(u.username)) : null,
                ),
              ),
      ),
    ]);
  }
}

class _SanctionSheet extends ConsumerStatefulWidget {
  const _SanctionSheet({required this.username, this.current});
  final String username;
  final Sanction? current;
  @override
  ConsumerState<_SanctionSheet> createState() => _SanctionSheetState();
}

class _SanctionSheetState extends ConsumerState<_SanctionSheet> {
  String kind = 'suspended';
  final reason = TextEditingController();
  DateTime? until;
  String? error;

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(adminRepositoryProvider);
    final cur = widget.current;
    final lang = ref.watch(langProvider);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('@${widget.username}', style: Theme.of(context).textTheme.titleMedium),
        if (cur != null && cur.isActive(DateTime.now())) ...[
          const SizedBox(height: 8),
          Text('Currently ${cur.kind}${cur.until != null ? ' until ${shortDate(cur.until, lang)}' : ''}: ${cur.reason}'),
          const SizedBox(height: 8),
          BusyButton(
            outlined: true,
            label: 'Lift sanction',
            onPressed: () async {
              await repo.liftBan(widget.username);
              if (context.mounted) Navigator.pop(context, true);
            },
          ),
          const Divider(height: 24),
        ],
        SegmentedButton<String>(
          segments: const [ButtonSegment(value: 'suspended', label: Text('Suspend')), ButtonSegment(value: 'banned', label: Text('Ban'))],
          selected: {kind},
          onSelectionChanged: (v) => setState(() => kind = v.first),
        ),
        const SizedBox(height: 12),
        TextField(controller: reason, maxLines: 2, decoration: const InputDecoration(labelText: 'Reason (shown to the user)')),
        if (kind == 'suspended')
          TextButton.icon(
            icon: const Icon(Icons.event),
            label: Text(until == null ? 'Pick end date' : 'Until ${shortDate(until!.toIso8601String(), lang)}'),
            onPressed: () async {
              final now = DateTime.now();
              final d = await showDatePicker(context: context, initialDate: now.add(const Duration(days: 7)), firstDate: now, lastDate: now.add(const Duration(days: 3650)));
              if (d != null) setState(() => until = d);
            },
          ),
        if (error != null) Text(error!, style: TextStyle(color: context.c.danger)),
        const SizedBox(height: 8),
        BusyButton(
          danger: true,
          label: kind == 'banned' ? 'Ban' : 'Suspend',
          onPressed: () async {
            final err = validateSanction(kind, reason.text, until);
            setState(() => error = err);
            if (err != null) return;
            await repo.putBan(widget.username, reason.text, kind == 'suspended' ? until : null);
            if (context.mounted) Navigator.pop(context, true);
          },
        ),
      ]),
    );
  }
}
