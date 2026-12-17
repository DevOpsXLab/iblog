import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/http/problem.dart';
import '../../../shared/providers.dart';
import '../../../shared/ui/theme.dart';
import '../../../shared/ui/widgets.dart';
import '../../identity/application/session.dart';
import '../../identity/domain/account.dart';
import '../infrastructure/account_security_repository.dart';

/// Shared shell: title, body, and a done state.
class _Page extends StatelessWidget {
  const _Page({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          ...children,
        ]),
      );
}

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotState();
}

class _ForgotState extends ConsumerState<ForgotPasswordScreen> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  bool sent = false;

  @override
  Widget build(BuildContext context) => _Page(title: 'Reset your password', children: [
        if (sent)
          const Text('If an account uses that email, a reset link is on its way. Check your inbox.')
        else
          Form(
            key: form,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Enter your account email and we will send a reset link.', style: TextStyle(color: context.c.muted)),
              const SizedBox(height: 16),
              TextFormField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: Validate.email,
              ),
              const SizedBox(height: 16),
              BusyButton(
                label: 'Send reset link',
                onPressed: () async {
                  if (!form.currentState!.validate()) return;
                  await ref.read(accountSecurityRepositoryProvider).forgot(email.text);
                  setState(() => sent = true);
                },
              ),
            ]),
          ),
      ]);
}

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key, required this.token});
  final String token;
  @override
  ConsumerState<ResetPasswordScreen> createState() => _ResetState();
}

class _ResetState extends ConsumerState<ResetPasswordScreen> {
  final form = GlobalKey<FormState>();
  final pw = TextEditingController();
  final confirmPw = TextEditingController();

  @override
  Widget build(BuildContext context) => _Page(title: 'Choose a new password', children: [
        if (widget.token.isEmpty)
          const Text('This reset link is incomplete. Open the link from the email again.')
        else
          Form(
            key: form,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextFormField(controller: pw, obscureText: true, decoration: const InputDecoration(labelText: 'New password'), validator: Validate.newPassword),
              const SizedBox(height: 12),
              TextFormField(
                controller: confirmPw,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Confirm password'),
                validator: (v) => v == pw.text ? null : "Passwords don't match",
              ),
              const SizedBox(height: 16),
              BusyButton(
                label: 'Set password',
                onPressed: () async {
                  if (!form.currentState!.validate()) return;
                  await ref.read(accountSecurityRepositoryProvider).reset(widget.token, pw.text);
                  if (!context.mounted) return;
                  toast(context, 'Password updated. Sign in with your new password.');
                  context.go('/auth/login');
                },
              ),
            ]),
          ),
      ]);
}

/// Opened from the email link (`?code=`), or from the app to resend the email.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key, required this.code});
  final String code;
  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyState();
}

class _VerifyState extends ConsumerState<VerifyEmailScreen> {
  Object? error;
  bool done = false;

  @override
  void initState() {
    super.initState();
    if (widget.code.isNotEmpty) Future.microtask(_verify);
  }

  Future<void> _verify() async {
    try {
      await ref.read(accountSecurityRepositoryProvider).verifyEmail(widget.code);
      ref.invalidate(meProvider);
      if (mounted) setState(() => done = true);
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider).value;
    return _Page(title: 'Verify your email', children: [
      if (done)
        const Text('Your email is verified. Thanks!')
      else if (widget.code.isNotEmpty && error == null)
        loader
      else ...[
        if (error != null) Text(errorMessage(error!), style: TextStyle(color: context.c.danger)),
        if (me != null) ...[
          const SizedBox(height: 12),
          Text('We sent a link to ${me.email}. Open it on this device to finish.'),
          const SizedBox(height: 16),
          BusyButton(
            label: 'Send the link again',
            onPressed: () async {
              await ref.read(accountSecurityRepositoryProvider).resendVerification();
              if (context.mounted) toast(context, 'Sent. Check your inbox.');
            },
          ),
        ],
      ],
    ]);
  }
}

class UnsubscribeScreen extends ConsumerStatefulWidget {
  const UnsubscribeScreen({super.key, required this.s, required this.a, required this.sig});
  final String s, a, sig;
  @override
  ConsumerState<UnsubscribeScreen> createState() => _UnsubState();
}

class _UnsubState extends ConsumerState<UnsubscribeScreen> {
  bool done = false;

  @override
  Widget build(BuildContext context) {
    final valid = widget.s.isNotEmpty && widget.sig.isNotEmpty;
    return _Page(title: 'Unsubscribe', children: [
      if (!valid)
        const Text('This link is incomplete. Open the link from the email again.')
      else if (done)
        const Text('Done. You will not get these emails anymore.')
      else ...[
        const Text('Stop getting new-story emails from this writer?'),
        const SizedBox(height: 16),
        BusyButton(
          label: 'Unsubscribe',
          onPressed: () async {
            await ref.read(accountSecurityRepositoryProvider).unsubscribe(widget.s, widget.a, widget.sig);
            setState(() => done = true);
          },
        ),
      ],
      const SizedBox(height: 16),
      TextButton(onPressed: () => context.go('/'), child: Text(ref.watch(tProvider)('page.backHome'))),
    ]);
  }
}
