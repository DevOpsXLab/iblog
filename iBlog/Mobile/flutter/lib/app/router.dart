import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../contexts/account/ui/auth_pages.dart';
import '../contexts/admin/application/access.dart';
import '../contexts/admin/ui/admin_shell.dart';
import '../contexts/account/ui/settings_screen.dart';
import '../contexts/collections/ui/library_screen.dart';
import '../contexts/collections/ui/list_screen.dart';
import '../contexts/collections/ui/publication_screens.dart';
import '../contexts/collections/ui/series_screen.dart';
import '../contexts/engagement/ui/notifications_screen.dart';
import '../contexts/identity/ui/auth_forms.dart';
import '../contexts/publishing/ui/editor_screen.dart';
import '../contexts/publishing/ui/stats_screen.dart';
import '../contexts/publishing/ui/stories_screen.dart';
import '../contexts/reading/ui/article_screen.dart';
import '../contexts/reading/ui/home_screen.dart';
import '../contexts/reading/ui/me_screen.dart';
import '../contexts/reading/ui/profile_screen.dart';
import '../contexts/reading/ui/search_screen.dart';
import '../contexts/reading/ui/tag_screen.dart';
import '../shared/analytics.dart';
import '../shared/legal/legal_screen.dart';
import '../shared/providers.dart';
import '../shared/ui/widgets.dart';
import 'tabs.dart';

/// Paths a signed-out reader is sent to sign in for.
bool _needsAuth(String path) => path.startsWith('/me/') || path == '/new-story' || path.endsWith('/edit');

String _q(GoRouterState s, String k) => s.uri.queryParameters[k] ?? '';

/// Builds `page` for "/@name" paths; any other first segment is not found.
Widget _atUser(GoRouterState s, Widget Function(String username) page) {
  final u = s.pathParameters['user']!;
  if (u.startsWith('@') && u.length > 1) return page(u.substring(1));
  return Scaffold(appBar: AppBar(), body: ErrorView(Exception('Page not found: ${s.uri.path}')));
}

final routerProvider = Provider<GoRouter>((ref) {
  final store = ref.watch(tokenStoreProvider);
  // Re-run redirects when the admin permissions or the chosen app change.
  final roleTick = ValueNotifier(0);
  ref.listen(adminAccessProvider, (_, _) => roleTick.value++);
  ref.listen(appModeProvider, (_, _) => roleTick.value++);
  final router = GoRouter(
    refreshListenable: Listenable.merge([store, roleTick]),
    redirect: (ctx, s) {
      // iblog://p/slug carries the first segment as the host.
      if (s.uri.scheme == 'iblog' && s.uri.host.isNotEmpty) {
        return Uri(path: '/${s.uri.host}${s.uri.path}', query: s.uri.hasQuery ? s.uri.query : null).toString();
      }
      // Role decides the app: admins land in the admin panel, readers in the client.
      final perms = ref.read(adminAccessProvider).value;
      final isAdmin = store.value != null && (perms?.isAdmin ?? false);
      if (s.uri.path == '/admin') {
        if (store.value == null) return '/auth/login?next=/admin';
        if (perms == null) return null; // still loading; AdminShell shows a spinner
        return isAdmin ? null : '/';
      }
      if (s.uri.path == '/' && isAdmin && ref.read(appModeProvider) == 'admin') return '/admin';
      if (_needsAuth(s.uri.path) && store.value == null) {
        return Uri(path: '/auth/login', queryParameters: {'next': s.uri.toString()}).toString();
      }
      return null;
    },
    errorBuilder: (ctx, s) => Scaffold(appBar: AppBar(), body: ErrorView(Exception('Page not found: ${s.uri.path}'))),
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (ctx, s, shell) => TabsShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/', builder: (_, _) => const HomeScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/search', builder: (_, s) => SearchScreen(initial: _q(s, 'q')))]),
          StatefulShellBranch(routes: [GoRoute(path: '/me', builder: (_, _) => const MeScreen())]),
        ],
      ),
      GoRoute(path: '/admin', builder: (_, _) => const AdminShell()),
      GoRoute(path: '/auth/login', builder: (_, s) => LoginScreen(next: _q(s, 'next'))),
      GoRoute(path: '/auth/register', builder: (_, s) => RegisterScreen(next: _q(s, 'next'))),
      GoRoute(path: '/forgot-password', builder: (_, _) => const ForgotPasswordScreen()),
      GoRoute(path: '/reset-password', builder: (_, s) => ResetPasswordScreen(token: _q(s, 'token'))),
      GoRoute(path: '/verify-email', builder: (_, s) => VerifyEmailScreen(code: _q(s, 'code'))),
      GoRoute(
        path: '/unsubscribe',
        builder: (_, s) => UnsubscribeScreen(s: _q(s, 's'), a: _q(s, 'a'), sig: _q(s, 'sig')),
      ),
      GoRoute(path: '/terms', builder: (_, _) => const LegalScreen(doc: 'terms')),
      GoRoute(path: '/privacy', builder: (_, _) => const LegalScreen(doc: 'privacy')),
      GoRoute(path: '/new-story', builder: (_, _) => const EditorScreen()),
      GoRoute(path: '/me/notifications', builder: (_, _) => const NotificationsScreen()),
      GoRoute(path: '/me/library', builder: (_, _) => const LibraryScreen()),
      GoRoute(path: '/me/stories', builder: (_, _) => const StoriesScreen()),
      GoRoute(path: '/me/stats', builder: (_, _) => const StatsScreen()),
      GoRoute(path: '/me/publications', builder: (_, _) => const MyPublicationsScreen()),
      GoRoute(path: '/me/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(path: '/tag/:tag', builder: (_, s) => TagScreen(tag: s.pathParameters['tag']!)),
      GoRoute(path: '/lists/:slug', builder: (_, s) => ListScreen(slug: s.pathParameters['slug']!)),
      GoRoute(path: '/series/:slug', builder: (_, s) => SeriesScreen(slug: s.pathParameters['slug']!)),
      GoRoute(path: '/pub/:slug', builder: (_, s) => PublicationScreen(slug: s.pathParameters['slug']!)),
      GoRoute(path: '/post/:id', builder: (_, s) => ArticleScreen.byId(int.tryParse(s.pathParameters['id']!) ?? 0)),
      GoRoute(path: '/posts/:slug', builder: (_, s) => ArticleScreen(slug: s.pathParameters['slug']!)),
      GoRoute(path: '/p/:slug', builder: (_, s) => ArticleScreen(slug: s.pathParameters['slug']!)),
      // /p/{id}/edit shares the segment with the reader route, like the web.
      GoRoute(
        path: '/p/:slug/edit',
        builder: (_, s) {
          final id = int.tryParse(s.pathParameters['slug']!);
          return id == null || id <= 0 ? Scaffold(appBar: AppBar(), body: ErrorView(Exception('Page not found'))) : EditorScreen(id: id);
        },
      ),
      // "/@user" and "/@user/slug" last: they match any first segment.
      GoRoute(
        path: '/:user',
        builder: (_, s) => _atUser(s, (u) => ProfileScreen(username: u)),
        routes: [
          GoRoute(path: ':slug', builder: (_, s) => _atUser(s, (_) => ArticleScreen(slug: s.pathParameters['slug']!))),
        ],
      ),
    ],
  );
  final analytics = ref.read(analyticsProvider);
  void track() => analytics.pageView(router.routerDelegate.currentConfiguration.uri.path);
  router.routerDelegate.addListener(track);
  ref.onDispose(() {
    roleTick.dispose();
    router.routerDelegate.removeListener(track);
    router.dispose();
  });
  return router;
});
