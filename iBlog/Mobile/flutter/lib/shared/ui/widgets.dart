import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../env.dart';
import '../format.dart';
import '../http/problem.dart';
import '../providers.dart';
import 'theme.dart';

void toast(BuildContext context, String message, {bool error = false}) {
  final m = ScaffoldMessenger.maybeOf(context);
  m?.hideCurrentSnackBar();
  m?.showSnackBar(SnackBar(
    content: Text(message),
    backgroundColor: error ? context.c.danger : null,
  ));
}

void toastError(BuildContext context, Object e) => toast(context, errorMessage(e), error: true);

Future<bool> confirm(BuildContext context, String title, {String? body, String ok = 'OK', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: body == null ? null : Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(ok, style: danger ? TextStyle(color: ctx.c.danger) : null),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Asks for one line of text; null when cancelled.
Future<String?> prompt(BuildContext context, String title, {String initial = '', String? hint, bool obscure = false}) {
  final ctl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctl,
        autofocus: true,
        obscureText: obscure,
        decoration: InputDecoration(hintText: hint),
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(ctx, ctl.text), child: const Text('OK')),
      ],
    ),
  );
}

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.url = '', this.size = 36});
  final String name;
  final String url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final fallback = Text(initials(name), style: TextStyle(color: c.onAccent, fontSize: size * 0.38, fontWeight: FontWeight.w600));
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: c.accent,
      foregroundImage: url.isEmpty ? null : CachedNetworkImageProvider(absoluteUrl(url)),
      child: fallback,
    );
  }
}

class NetImage extends StatelessWidget {
  const NetImage(this.url, {super.key, this.height, this.width, this.fit = BoxFit.cover, this.radius = 8});
  final String url;
  final double? height, width;
  final BoxFit fit;
  final double radius;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: CachedNetworkImage(
          imageUrl: absoluteUrl(url),
          height: height,
          width: width,
          fit: fit,
          placeholder: (_, _) => Container(height: height, width: width, color: context.c.card),
          errorWidget: (_, _, _) => Container(height: height, width: width, color: context.c.card),
        ),
      );
}

class ErrorView extends ConsumerWidget {
  const ErrorView(this.error, {super.key, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(tProvider);
    final notFound = error is ApiError && (error as ApiError).isNotFound;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(notFound ? t('page.notFound') : t('page.error'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(notFound ? t('page.notFoundBody') : errorMessage(error),
              textAlign: TextAlign.center, style: TextStyle(color: context.c.muted)),
          if (onRetry != null && !notFound) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: Text(t('page.tryAgain'))),
          ],
        ]),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView(this.text, {super.key, this.icon = Icons.inbox_outlined});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 40, color: context.c.muted),
            const SizedBox(height: 8),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: context.c.muted)),
          ]),
        ),
      );
}

const loader = Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()));

/// Renders an AsyncValue with shared loading and error states.
class AsyncView<V> extends StatelessWidget {
  const AsyncView(this.value, {super.key, required this.data, this.onRetry});
  final AsyncValue<V> value;
  final Widget Function(V) data;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => switch (value) {
        AsyncData(:final value) => data(value),
        AsyncError(:final error) => ErrorView(error, onRetry: onRetry),
        _ => loader,
      };
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: Row(children: [
          Expanded(
            child: Text(text.toUpperCase(),
                style: TextStyle(color: context.c.muted, fontSize: 12, letterSpacing: 1.2, fontWeight: FontWeight.w600)),
          ),
          ?trailing,
        ]),
      );
}

/// Button that shows a spinner while its async action runs and toasts errors.
class BusyButton extends StatefulWidget {
  const BusyButton({super.key, required this.label, required this.onPressed, this.outlined = false, this.danger = false});
  final String label;
  final Future<void> Function()? onPressed;
  final bool outlined;
  final bool danger;

  @override
  State<BusyButton> createState() => _BusyButtonState();
}

class _BusyButtonState extends State<BusyButton> {
  bool busy = false;

  Future<void> run() async {
    setState(() => busy = true);
    try {
      await widget.onPressed!();
    } catch (e) {
      if (mounted) toastError(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final child = busy
        ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
        : Text(widget.label);
    final onTap = busy || widget.onPressed == null ? null : run;
    final style = widget.danger ? FilledButton.styleFrom(backgroundColor: context.c.danger) : null;
    return widget.outlined
        ? OutlinedButton(onPressed: onTap, child: child)
        : FilledButton(onPressed: onTap, style: style, child: child);
  }
}
