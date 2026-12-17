import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../shared/format.dart';
import '../../../shared/http/client.dart';
import '../../../shared/media/pick_image.dart';
import '../../../shared/providers.dart';
import '../../../shared/ui/paged_list.dart';
import '../../../shared/ui/theme.dart';
import '../../../shared/ui/widgets.dart';
import '../../identity/application/session.dart';
import '../../identity/domain/account.dart';
import '../../preferences/ui/reading_panel.dart';
import '../../reading/domain/post.dart';
import '../domain/account.dart';
import '../infrastructure/account_security_repository.dart';

void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(tProvider);
    final me = ref.watch(meProvider).value;
    final consent = ref.watch(consentProvider);
    final c = context.c;
    return Scaffold(
      appBar: AppBar(title: Text(t('nav.settings'))),
      body: ListView(children: [
        const SectionTitle('Profile'),
        ListTile(
          leading: me == null ? null : Avatar(name: me.name, url: me.avatarUrl),
          title: Text(me?.name ?? ''),
          subtitle: const Text('Name, bio and photo'),
          trailing: const Icon(Icons.chevron_right),
          onTap: me == null ? null : () => _push(context, _ProfileEdit(me)),
        ),
        const SectionTitle('Account'),
        ListTile(
          leading: const Icon(Icons.email_outlined),
          title: Text(me?.email ?? ''),
          subtitle: Text(me?.emailVerified == true ? 'Verified' : 'Not verified'),
          trailing: me?.emailVerified == true ? null : const Icon(Icons.chevron_right),
          onTap: me?.emailVerified == true ? null : () => context.push('/verify-email'),
        ),
        ListTile(
          leading: const Icon(Icons.password),
          title: const Text('Change password'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _push(context, const _PasswordChange()),
        ),
        const SectionTitle('Security'),
        ListTile(
          leading: const Icon(Icons.verified_user_outlined),
          title: const Text('Two-factor authentication'),
          subtitle: Text(switch (ref.watch(mfaStatusProvider)) {
            AsyncData(:final value) => value.enabled ? 'On · ${value.backupCodesLeft} backup codes left' : 'Off',
            _ => '',
          }),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _push(context, const _TwoFactor()),
        ),
        ListTile(
          leading: const Icon(Icons.devices),
          title: const Text('Where you are signed in'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _push(context, const _Sessions()),
        ),
        const SectionTitle('Reading'),
        ListTile(
          leading: const Icon(Icons.palette_outlined),
          title: Text(t('footer.preferences')),
          onTap: () => showReadingPanel(context),
        ),
        ListTile(
          leading: const Icon(Icons.tag),
          title: const Text('Followed topics'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _push(context, const _Topics()),
        ),
        const SectionTitle('Privacy'),
        SwitchListTile(
          secondary: const Icon(Icons.analytics_outlined),
          title: const Text('Anonymous usage statistics'),
          subtitle: Text(t('cookie.body')),
          value: consent == 'all',
          onChanged: (v) => ref.read(consentProvider.notifier).set(v ? 'all' : 'necessary'),
        ),
        for (final (label, kind) in const [('Blocked', 'blocks'), ('Muted', 'mutes'), ('Hidden', 'hidden')])
          ListTile(
            leading: Icon(kind == 'blocks' ? Icons.block : (kind == 'mutes' ? Icons.volume_off_outlined : Icons.visibility_off_outlined)),
            title: Text(label),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _push(context, _Moderation(kind, label)),
          ),
        const SectionTitle('Danger zone'),
        ListTile(
          leading: const Icon(Icons.logout),
          title: const Text('Sign out everywhere'),
          onTap: () async {
            if (!await confirm(context, 'Sign out of every device?', ok: 'Sign out')) return;
            try {
              await ref.read(accountSecurityRepositoryProvider).logoutAll();
            } catch (_) {
              // The session is gone either way.
            }
            ref.read(tokenStoreProvider).set(null);
            if (context.mounted) context.go('/');
          },
        ),
        ListTile(
          leading: Icon(Icons.delete_forever, color: c.danger),
          title: Text('Delete account', style: TextStyle(color: c.danger)),
          onTap: () async {
            final pw = await prompt(context, 'Delete your account? This cannot be undone. Enter your password.', obscure: true);
            if (pw == null || pw.isEmpty) return;
            try {
              await ref.read(accountSecurityRepositoryProvider).deleteAccount(pw);
              ref.read(tokenStoreProvider).set(null);
              if (context.mounted) {
                toast(context, 'Your account was deleted.');
                context.go('/');
              }
            } catch (e) {
              if (context.mounted) toastError(context, e);
            }
          },
        ),
        const SizedBox(height: 32),
      ]),
    );
  }
}

class _ProfileEdit extends ConsumerStatefulWidget {
  const _ProfileEdit(this.me);
  final User me;
  @override
  ConsumerState<_ProfileEdit> createState() => _ProfileEditState();
}

class _ProfileEditState extends ConsumerState<_ProfileEdit> {
  late final name = TextEditingController(text: widget.me.displayName);
  late final bio = TextEditingController(text: widget.me.bio);
  late String avatar = widget.me.avatarUrl;
  bool uploading = false;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Center(
            child: Stack(children: [
              Avatar(name: name.text.isEmpty ? widget.me.username : name.text, url: avatar, size: 96),
              Positioned(
                right: 0,
                bottom: 0,
                child: IconButton.filled(
                  icon: uploading ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.photo_camera, size: 18),
                  onPressed: uploading
                      ? null
                      : () async {
                          setState(() => uploading = true);
                          try {
                            final url = await pickAndUpload(ref.read(httpProvider), maxWidth: 512);
                            if (url != null) setState(() => avatar = url);
                          } catch (e) {
                            if (context.mounted) toastError(context, e);
                          } finally {
                            if (mounted) setState(() => uploading = false);
                          }
                        },
                ),
              ),
            ]),
          ),
          if (avatar.isNotEmpty) Center(child: TextButton(onPressed: () => setState(() => avatar = ''), child: const Text('Remove photo'))),
          const SizedBox(height: 16),
          TextField(controller: name, maxLength: 60, decoration: const InputDecoration(labelText: 'Display name')),
          const SizedBox(height: 8),
          TextField(controller: bio, maxLines: 4, maxLength: 280, decoration: const InputDecoration(labelText: 'Bio')),
          const SizedBox(height: 16),
          BusyButton(
            label: 'Save',
            onPressed: () async {
              await ref.read(sessionProvider).updateProfile(displayName: name.text.trim(), bio: bio.text.trim(), avatarUrl: avatar);
              if (!context.mounted) return;
              toast(context, 'Profile saved.');
              Navigator.pop(context);
            },
          ),
        ]),
      );
}

class _PasswordChange extends ConsumerStatefulWidget {
  const _PasswordChange();
  @override
  ConsumerState<_PasswordChange> createState() => _PasswordChangeState();
}

class _PasswordChangeState extends ConsumerState<_PasswordChange> {
  final form = GlobalKey<FormState>();
  final old = TextEditingController();
  final pw = TextEditingController();
  final again = TextEditingController();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Change password')),
        body: Form(
          key: form,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            TextFormField(controller: old, obscureText: true, decoration: const InputDecoration(labelText: 'Current password'), validator: Validate.required),
            const SizedBox(height: 12),
            TextFormField(
              controller: pw,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'New password'),
              validator: (v) => Validate.newPassword(v) ?? (v == old.text ? 'Choose a different password' : null),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: again,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Confirm new password'),
              validator: (v) => v == pw.text ? null : "Passwords don't match",
            ),
            const SizedBox(height: 16),
            BusyButton(
              label: 'Update password',
              onPressed: () async {
                if (!form.currentState!.validate()) return;
                final s = await ref.read(accountSecurityRepositoryProvider).changePassword(old.text, pw.text);
                ref.read(sessionProvider).store(s);
                if (!context.mounted) return;
                toast(context, 'Password updated. Other devices were signed out.');
                Navigator.pop(context);
              },
            ),
          ]),
        ),
      );
}

class _TwoFactor extends ConsumerStatefulWidget {
  const _TwoFactor();
  @override
  ConsumerState<_TwoFactor> createState() => _TwoFactorState();
}

class _TwoFactorState extends ConsumerState<_TwoFactor> {
  ({String secret, String otpauthUrl})? setup;
  List<String>? codes;
  final code = TextEditingController();

  AccountSecurityRepository get repo => ref.read(accountSecurityRepositoryProvider);

  Widget _codes(List<String> list) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Backup codes', style: TextStyle(fontWeight: FontWeight.w700)),
        const Text('Each code works once. Keep them somewhere safe; they will not be shown again.'),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: context.c.card, borderRadius: BorderRadius.circular(8)),
          child: SelectableText(list.join('\n'), style: const TextStyle(fontFamily: 'monospace', fontSize: 16, height: 1.6)),
        ),
        TextButton.icon(
          icon: const Icon(Icons.copy),
          label: const Text('Copy'),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: list.join('\n')));
            toast(context, 'Copied');
          },
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(mfaStatusProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Two-factor authentication')),
      body: AsyncView(
        status,
        onRetry: () => ref.invalidate(mfaStatusProvider),
        data: (s) => ListView(padding: const EdgeInsets.all(16), children: [
          if (codes != null) ...[_codes(codes!), const SizedBox(height: 16)],
          if (s.enabled) ...[
            Text('Two-factor authentication is on. ${s.backupCodesLeft} backup codes left.'),
            const SizedBox(height: 16),
            TextField(controller: code, decoration: const InputDecoration(labelText: 'Code from your app')),
            const SizedBox(height: 12),
            BusyButton(
              outlined: true,
              label: 'New backup codes',
              onPressed: () async {
                final list = await repo.mfaBackupCodes(code.text);
                code.clear();
                setState(() => codes = list);
                ref.invalidate(mfaStatusProvider);
              },
            ),
            const SizedBox(height: 8),
            BusyButton(
              danger: true,
              label: 'Turn off',
              onPressed: () async {
                final pw = await prompt(context, 'Confirm with your password', obscure: true);
                if (pw == null || pw.isEmpty) return;
                await repo.mfaDisable(pw, code.text);
                code.clear();
                setState(() => codes = null);
                ref.invalidate(mfaStatusProvider);
              },
            ),
          ] else if (setup == null) ...[
            const Text('Protect your account with a code from an authenticator app (Google Authenticator, 1Password, Aegis…) when you sign in.'),
            const SizedBox(height: 16),
            BusyButton(label: 'Set up', onPressed: () async {
              final r = await repo.mfaSetup();
              setState(() => setup = r);
            }),
          ] else ...[
            const Text('Scan this code with your authenticator app, or enter the key by hand.'),
            const SizedBox(height: 16),
            if (isTotpUri(setup!.otpauthUrl))
              Center(
                child: Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(12),
                  child: QrImageView(data: setup!.otpauthUrl, size: 200),
                ),
              ),
            const SizedBox(height: 12),
            SelectableText(groupSecret(setup!.secret), textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'monospace', fontSize: 16)),
            const SizedBox(height: 16),
            TextField(
              controller: code,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              decoration: const InputDecoration(labelText: '6-digit code'),
            ),
            const SizedBox(height: 12),
            BusyButton(
              label: 'Turn on',
              onPressed: () async {
                final err = Validate.code(code.text);
                if (err != null) throw Exception(err);
                final list = await repo.mfaEnable(code.text);
                code.clear();
                setState(() {
                  setup = null;
                  codes = list;
                });
                ref.invalidate(mfaStatusProvider);
              },
            ),
          ],
        ]),
      ),
    );
  }
}

class _Sessions extends ConsumerWidget {
  const _Sessions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Where you are signed in')),
      body: AsyncView(
        ref.watch(devicesProvider),
        onRetry: () => ref.invalidate(devicesProvider),
        data: (list) => ListView(children: [
          for (final d in list)
            ListTile(
              leading: Icon(switch (deviceKind(d.userAgent)) {
                'mobile' => Icons.smartphone,
                'tablet' => Icons.tablet,
                'desktop' => Icons.computer,
                'cli' => Icons.terminal,
                _ => Icons.devices_other,
              }),
              title: Text(describeDevice(d.userAgent) + (d.current ? ' · this device' : '')),
              subtitle: Text([d.ip, 'active ${ago(d.lastSeenAt, lang)}'].where((s) => s.isNotEmpty).join(' · ')),
              trailing: d.current
                  ? null
                  : TextButton(
                      onPressed: () async {
                        try {
                          await ref.read(accountSecurityRepositoryProvider).revokeDevice(d.id);
                          ref.invalidate(devicesProvider);
                        } catch (e) {
                          if (context.mounted) toastError(context, e);
                        }
                      },
                      child: const Text('Sign out'),
                    ),
            ),
        ]),
      ),
    );
  }
}

class _Topics extends ConsumerWidget {
  const _Topics();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('Followed topics')),
        body: AsyncView(
          ref.watch(followedTagsProvider),
          data: (tags) => tags.isEmpty
              ? const EmptyView('You do not follow any topics yet. Open a topic and tap Follow.')
              : ListView(children: [
                  for (final t in tags)
                    ListTile(
                      title: Text('#$t'),
                      onTap: () => context.push('/tag/${Uri.encodeComponent(t)}'),
                      trailing: TextButton(
                        onPressed: () async {
                          await ref.read(accountSecurityRepositoryProvider).followTag(t, false);
                          ref.invalidate(followedTagsProvider);
                        },
                        child: const Text('Unfollow'),
                      ),
                    ),
                ]),
        ),
      );
}

/// Blocked users, muted users or hidden items, with undo.
class _Moderation extends ConsumerStatefulWidget {
  const _Moderation(this.kind, this.title);
  final String kind, title;
  @override
  ConsumerState<_Moderation> createState() => _ModerationState();
}

class _ModerationState extends ConsumerState<_Moderation> {
  int gen = 0;

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(accountSecurityRepositoryProvider);
    Future<void> undo(Future<void> Function() f) async {
      try {
        await f();
        setState(() => gen++);
      } catch (e) {
        if (context.mounted) toastError(context, e);
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: widget.kind == 'hidden'
          ? PagedList<Hidden>(
              key: ValueKey(gen),
              load: repo.hidden,
              empty: 'Nothing hidden.',
              itemBuilder: (_, h, _) => ListTile(
                title: Text(h.kind == 'tag' ? '#${h.target}' : (h.kind == 'author' ? '@${h.target}' : 'Story ${h.target}')),
                subtitle: Text(h.kind),
                trailing: TextButton(onPressed: () => undo(() => repo.unhide(h.kind, h.target)), child: const Text('Show')),
              ),
            )
          : PagedList<UserSummary>(
              key: ValueKey(gen),
              load: (PageRequest r) => widget.kind == 'blocks' ? repo.blocks(r) : repo.mutes(r),
              empty: widget.kind == 'blocks' ? 'You have not blocked anyone.' : 'You have not muted anyone.',
              itemBuilder: (_, u, _) => ListTile(
                leading: Avatar(name: u.name, url: u.avatarUrl),
                title: Text(u.name),
                subtitle: Text('@${u.username}'),
                trailing: TextButton(
                  onPressed: () => undo(() => widget.kind == 'blocks' ? repo.block(u.username, false) : repo.mute(u.username, false)),
                  child: Text(widget.kind == 'blocks' ? 'Unblock' : 'Unmute'),
                ),
              ),
            ),
    );
  }
}
