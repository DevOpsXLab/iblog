import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/i18n/i18n.dart';
import '../../../shared/providers.dart';
import '../../../shared/ui/theme.dart';
import '../../../shared/ui/widgets.dart';
import '../../admin/application/access.dart';
import '../../engagement/application/realtime.dart';
import '../../identity/application/session.dart';
import '../../preferences/ui/reading_panel.dart';

class MeScreen extends ConsumerWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(tProvider);
    final signedIn = ref.watch(signedInProvider);
    final me = ref.watch(meProvider).value;
    final unread = ref.watch(unreadCountProvider).value ?? 0;
    final lang = ref.watch(langProvider);
    final c = context.c;

    ListTile item(IconData icon, String label, String path, {Widget? trailing}) => ListTile(
          leading: Icon(icon),
          title: Text(label),
          trailing: trailing ?? const Icon(Icons.chevron_right),
          onTap: () => context.push(path),
        );

    return Scaffold(
      appBar: AppBar(title: Text(t('tab.me'))),
      body: ListView(children: [
        if (!signedIn)
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(t('me.signedOut'), style: TextStyle(color: c.muted, fontSize: 15)),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => context.push('/auth/login'), child: Text(t('nav.signIn'))),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: () => context.push('/auth/register'), child: Text(t('nav.getStarted'))),
            ]),
          )
        else ...[
          if (me != null)
            ListTile(
              contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              leading: Avatar(name: me.name, url: me.avatarUrl, size: 52),
              title: Text(me.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
              subtitle: Text('@${me.username}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/@${me.username}'),
            ),
          if (me != null && !me.emailVerified && me.email.isNotEmpty)
            ListTile(
              leading: Icon(Icons.mark_email_unread_outlined, color: c.danger),
              title: const Text('Verify your email'),
              subtitle: Text(me.email),
              onTap: () => context.push('/verify-email'),
            ),
          const Divider(),
          item(Icons.notifications_outlined, t('nav.notifications'), '/me/notifications',
              trailing: unread > 0 ? Badge(label: Text(unread > 99 ? '99+' : '$unread')) : null),
          item(Icons.bookmark_border, t('nav.library'), '/me/library'),
          item(Icons.article_outlined, t('nav.stories'), '/me/stories'),
          item(Icons.insights_outlined, t('nav.stats'), '/me/stats'),
          item(Icons.groups_outlined, t('nav.publications'), '/me/publications'),
          item(Icons.settings_outlined, t('nav.settings'), '/me/settings'),
          if (ref.watch(adminAccessProvider).value?.isAdmin ?? false)
            ListTile(
              leading: Icon(Icons.admin_panel_settings_outlined, color: c.accent),
              title: const Text('Admin panel'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                ref.read(appModeProvider.notifier).set('admin');
                context.go('/admin');
              },
            ),
        ],
        const Divider(),
        SectionTitle(t('me.appearance')),
        ListTile(
          leading: const Icon(Icons.palette_outlined),
          title: Text(t('footer.preferences')),
          onTap: () => showReadingPanel(context),
        ),
        SectionTitle(t('me.language')),
        RadioGroup<String>(
          groupValue: lang,
          onChanged: (v) => ref.read(langProvider.notifier).set(v!),
          child: Column(children: [
            for (final l in langs) RadioListTile<String>(value: l, title: Text(langLabels[l]!)),
          ]),
        ),
        SectionTitle(t('me.about')),
        ListTile(title: Text(t('legal.terms')), onTap: () => context.push('/terms')),
        ListTile(title: Text(t('legal.privacy')), onTap: () => context.push('/privacy')),
        if (signedIn) ...[
          const Divider(),
          ListTile(
            leading: Icon(Icons.logout, color: c.danger),
            title: Text(t('nav.signOut'), style: TextStyle(color: c.danger)),
            onTap: () => ref.read(sessionProvider).logout(),
          ),
        ],
        const SizedBox(height: 32),
      ]),
    );
  }
}
