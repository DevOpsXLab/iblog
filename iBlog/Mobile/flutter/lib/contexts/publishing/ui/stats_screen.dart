import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/format.dart';
import '../../../shared/http/page.dart';
import '../../../shared/providers.dart';
import '../../../shared/ui/theme.dart';
import '../../../shared/ui/widgets.dart';
import '../domain/story.dart';
import '../infrastructure/story_repository.dart';

final _allStatsProvider = FutureProvider.autoDispose<List<PostStat>>((ref) async {
  final repo = ref.watch(storyRepositoryProvider);
  final all = <PostStat>[];
  PageRequest? req = const PageRequest(limit: 100);
  for (var i = 0; req != null && i < 10; i++) {
    final p = await repo.stats(req);
    all.addAll(p.items);
    req = p.items.isEmpty ? null : nextPageRequest(p.meta, 100);
  }
  return all;
});

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(tProvider);
    final c = context.c;
    return Scaffold(
      appBar: AppBar(title: Text(t('nav.stats'))),
      body: AsyncView(
        ref.watch(_allStatsProvider),
        onRetry: () => ref.invalidate(_allStatsProvider),
        data: (rows) {
          if (rows.isEmpty) return const EmptyView('Publish a story to see how it does.', icon: Icons.insights_outlined);
          final tot = totals(rows);
          return RefreshIndicator(
            onRefresh: () => ref.refresh(_allStatsProvider.future),
            child: ListView(children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  for (final (label, n) in [('Views', tot.views), ('Reads', tot.reads), ('Claps', tot.claps), ('Responses', tot.comments)])
                    Expanded(
                      child: Column(children: [
                        Text(compact(n), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                        Text(label, style: TextStyle(color: c.muted, fontSize: 12)),
                      ]),
                    ),
                ]),
              ),
              const Divider(),
              for (final s in rows)
                ExpansionTile(
                  title: Text(s.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: Text('${compact(s.views)} views · ${compact(s.reads)} reads · ${pct(s.readRatio)} read ratio · ${s.claps} claps',
                      style: TextStyle(color: c.muted, fontSize: 12)),
                  children: [_Daily(s.postId)],
                ),
            ]),
          );
        },
      ),
    );
  }
}

/// Last 30 days of views (bar) and reads (accent), scaled to the busiest day.
class _Daily extends ConsumerWidget {
  const _Daily(this.postId);
  final int postId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    return AsyncView(
      ref.watch(dailyStatsProvider(postId)),
      data: (days) {
        if (days.isEmpty) return const Padding(padding: EdgeInsets.all(16), child: Text('No data yet.'));
        final max = days.fold<int>(1, (m, d) => d.views > m ? d.views : m);
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              height: 96,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final d in days)
                  Expanded(
                    child: Tooltip(
                      message: '${d.date}: ${d.views} views, ${d.reads} reads',
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1),
                        child: Stack(alignment: Alignment.bottomCenter, children: [
                          Container(height: 96 * d.views / max, color: c.line),
                          Container(height: 96 * d.reads / max, color: c.accent),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 6),
            Text('${days.first.date} – ${days.last.date} · grey views, colour reads', style: TextStyle(color: c.muted, fontSize: 11)),
          ]),
        );
      },
    );
  }
}
