import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/format.dart';
import '../../../shared/providers.dart';
import '../../../shared/ui/paged_list.dart';
import '../../../shared/ui/theme.dart';
import '../../../shared/ui/widgets.dart';
import '../application/realtime.dart';
import '../domain/engagement.dart';
import '../infrastructure/engagement_repository.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(tProvider);
    final repo = ref.read(engagementRepositoryProvider);
    final tick = ref.watch(notificationsTickProvider);
    final lang = ref.watch(langProvider);
    final c = context.c;
    return Scaffold(
      appBar: AppBar(
        title: Text(t('nav.notifications')),
        actions: [
          TextButton(
            onPressed: () async {
              try {
                await repo.markAllRead();
                ref.invalidate(unreadCountProvider);
                ref.read(notificationsTickProvider.notifier).bump();
              } catch (e) {
                if (context.mounted) toastError(context, e);
              }
            },
            child: const Text('Mark all read'),
          ),
        ],
      ),
      body: PagedList<AppNotification>(
        key: ValueKey(tick),
        load: (r) async => (await repo.notifications(r)).page,
        empty: 'No notifications yet.',
        itemBuilder: (ctx, n, _) => ListTile(
          tileColor: n.unread ? c.highlight.withValues(alpha: 0.15) : null,
          leading: Avatar(name: n.actor),
          title: Text(describeNotification(n)),
          subtitle: Text(ago(n.createdAt, lang)),
          trailing: n.unread ? Icon(Icons.circle, size: 10, color: c.accent) : null,
          onTap: () {
            if (n.postId != 0) {
              ctx.push('/post/${n.postId}');
            } else if (n.actor.isNotEmpty) {
              ctx.push('/@${n.actor}');
            }
          },
        ),
      ),
    );
  }
}
