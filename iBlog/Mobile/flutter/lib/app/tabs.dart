import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../contexts/engagement/application/realtime.dart';
import '../shared/providers.dart';
import '../shared/ui/auth_guard.dart';

class TabsShell extends ConsumerWidget {
  const TabsShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(tProvider);
    ref.watch(liveNotificationsProvider);
    final unread = ref.watch(unreadCountProvider).value ?? 0;
    // Branch order: home, search, me. "Write" is an action, not a branch.
    final index = shell.currentIndex == 2 ? 3 : shell.currentIndex;
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) {
          if (i == 2) {
            requireAuth(context, ref, () => context.push('/new-story'));
            return;
          }
          final b = i == 3 ? 2 : i;
          shell.goBranch(b, initialLocation: b == shell.currentIndex);
        },
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home), label: t('tab.home')),
          NavigationDestination(icon: const Icon(Icons.search), label: t('tab.search')),
          NavigationDestination(icon: const Icon(Icons.edit_outlined), label: t('tab.write')),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text(unread > 99 ? '99+' : '$unread'),
              child: const Icon(Icons.person_outline),
            ),
            selectedIcon: const Icon(Icons.person),
            label: t('tab.me'),
          ),
        ],
      ),
    );
  }
}
