import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/analytics.dart';
import '../../../shared/env.dart';
import '../../../shared/http/problem.dart';
import '../../../shared/providers.dart';
import '../../../shared/ui/theme.dart';
import '../../../shared/ui/turnstile.dart';
import '../application/session.dart';
import '../domain/account.dart';

/// Leaves the auth screen: back to `next` when given, else home.
void _done(BuildContext context, String next) {
  if (next.isNotEmpty && next.startsWith('/') && !next.startsWith('/auth/')) {
    context.go(next);
  } else {
    // "/" redirects admins to the admin panel once their roles load.
    context.go('/');
  }
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.next = ''});
  final String next;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final form = GlobalKey<FormState>();
  final login = TextEditingController();
  final password = TextEditingController();
  final code = TextEditingController();
  String? mfaToken;
  String? error;
  bool busy = false;

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    final s = ref.read(sessionProvider);
    try {
      if (mfaToken == null) {
        final t = await s.login(login.text, password.text);
        if (t != null) {
          setState(() => mfaToken = t);
          return;
        }
      } else {
        await s.loginMfa(mfaToken!, code.text);
      }
      if (mounted) _done(context, widget.next);
    } catch (e) {
      setState(() => error = e is ApiError && e.isUnauthorized && mfaToken == null ? 'Wrong email/username or password.' : errorMessage(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(tProvider);
    final c = context.c;
    return Scaffold(
      appBar: AppBar(),
      body: Form(
        key: form,
        child: ListView(padding: const EdgeInsets.all(24), children: [
          Text(t('auth.welcomeBack'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 24),
          if (mfaToken == null) ...[
            TextFormField(
              controller: login,
              autofillHints: const [AutofillHints.username, AutofillHints.email],
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: InputDecoration(labelText: t('auth.emailOrUsername')),
              validator: Validate.required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: password,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              decoration: InputDecoration(labelText: t('auth.password')),
              validator: Validate.required,
              onFieldSubmitted: (_) => submit(),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: () => context.push('/forgot-password'), child: Text(t('auth.forgot'))),
            ),
          ] else ...[
            Text(t('auth.mfaHint'), style: TextStyle(color: c.muted)),
            const SizedBox(height: 12),
            TextFormField(
              controller: code,
              autofocus: true,
              keyboardType: TextInputType.visiblePassword,
              autofillHints: const [AutofillHints.oneTimeCode],
              decoration: InputDecoration(labelText: t('auth.code')),
              validator: Validate.code,
              onFieldSubmitted: (_) => submit(),
            ),
            const SizedBox(height: 12),
          ],
          if (error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(error!, style: TextStyle(color: c.danger))),
          FilledButton(
            onPressed: busy ? null : submit,
            child: busy
                ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(mfaToken == null ? t('auth.signIn') : t('auth.verify')),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text.rich(TextSpan(text: t('auth.noAccount'), children: [
              TextSpan(
                text: t('auth.createOne'),
                style: TextStyle(color: c.accent, fontWeight: FontWeight.w600),
                recognizer: TapGestureRecognizer()
                  ..onTap = () => context.pushReplacement(Uri(path: '/auth/register', queryParameters: {'next': widget.next}).toString()),
              ),
            ])),
          ),
        ]),
      ),
    );
  }
}

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key, this.next = ''});
  final String next;

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final form = GlobalKey<FormState>();
  final username = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  String captcha = '';
  String? error;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    ref.read(analyticsProvider).signupOpen();
  }

  Future<void> submit(String siteKey) async {
    if (!form.currentState!.validate()) return;
    final t = ref.read(tProvider);
    if (siteKey.isNotEmpty && captcha.isEmpty) {
      setState(() => error = t('auth.captchaRequired'));
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref.read(sessionProvider).register(
            username: username.text,
            email: email.text,
            password: password.text,
            captcha: captcha.isEmpty ? null : captcha,
          );
      if (mounted) _done(context, widget.next);
    } catch (e) {
      setState(() => error = e is ApiError && e.isConflict ? 'That username or email is already taken.' : errorMessage(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(tProvider);
    final c = context.c;
    final cfgKey = ref.watch(publicConfigProvider).value?.captchaSiteKey ?? '';
    final siteKey = turnstileSiteKey.isNotEmpty ? turnstileSiteKey : cfgKey;
    final link = TextStyle(color: c.accent);
    final agree = t('auth.agree').split(RegExp(r'(\{terms\}|\{privacy\})'));
    return Scaffold(
      appBar: AppBar(),
      body: Form(
        key: form,
        child: ListView(padding: const EdgeInsets.all(24), children: [
          Text(t('auth.join'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 24),
          TextFormField(
            controller: username,
            autocorrect: false,
            autofillHints: const [AutofillHints.newUsername],
            decoration: InputDecoration(labelText: t('auth.username')),
            validator: Validate.username,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            autofillHints: const [AutofillHints.email],
            decoration: InputDecoration(labelText: t('auth.email')),
            validator: Validate.email,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: password,
            obscureText: true,
            autofillHints: const [AutofillHints.newPassword],
            decoration: InputDecoration(labelText: t('auth.password')),
            validator: Validate.newPassword,
          ),
          const SizedBox(height: 12),
          if (siteKey.isNotEmpty)
            Turnstile(
              siteKey: siteKey,
              lang: ref.watch(langProvider),
              dark: c.dark,
              onToken: (v) => setState(() => captcha = v),
            ),
          if (agree.length == 3)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text.rich(TextSpan(style: TextStyle(color: c.muted, fontSize: 13), children: [
                TextSpan(text: agree[0]),
                TextSpan(text: t('legal.terms'), style: link, recognizer: TapGestureRecognizer()..onTap = () => context.push('/terms')),
                TextSpan(text: agree[1]),
                TextSpan(text: t('legal.privacy'), style: link, recognizer: TapGestureRecognizer()..onTap = () => context.push('/privacy')),
                TextSpan(text: agree[2]),
              ])),
            ),
          if (error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(error!, style: TextStyle(color: c.danger))),
          FilledButton(
            onPressed: busy ? null : () => submit(siteKey),
            child: busy
                ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(t('auth.signUp')),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text.rich(TextSpan(text: t('auth.haveAccount'), children: [
              TextSpan(
                text: t('auth.signIn'),
                style: TextStyle(color: c.accent, fontWeight: FontWeight.w600),
                recognizer: TapGestureRecognizer()
                  ..onTap = () => context.pushReplacement(Uri(path: '/auth/login', queryParameters: {'next': widget.next}).toString()),
              ),
            ])),
          ),
        ]),
      ),
    );
  }
}
