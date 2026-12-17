import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../shared/env.dart';
import '../../../shared/providers.dart';
import '../../../shared/ui/theme.dart';
import '../../../shared/ui/widgets.dart';
import '../../preferences/domain/reading.dart';

/// In-app path for a link inside a story, or null for external links.
String? inAppPath(String href) {
  if (href.startsWith('/')) return href;
  final web = Uri.tryParse(webOrigin);
  final u = Uri.tryParse(href);
  if (web != null && u != null && u.host.isNotEmpty && u.host == web.host) {
    return u.replace(scheme: '', host: '', port: null).toString().replaceFirst(RegExp(r'^//'), '');
  }
  return null;
}

Future<void> openLink(BuildContext context, String href) async {
  final p = inAppPath(href);
  if (p != null) {
    context.push(p);
    return;
  }
  final u = Uri.tryParse(href);
  if (u == null || !(u.scheme == 'http' || u.scheme == 'https' || u.scheme == 'mailto')) return;
  await launchUrl(u, mode: LaunchMode.externalApplication);
}

/// Story markdown with the reader's typeface, size, weight and bionic preference.
class ArticleBody extends ConsumerWidget {
  const ArticleBody(this.markdown, {super.key});
  final String markdown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(readingPrefsProvider);
    final c = context.c;
    final face = typefaceOf(prefs.typeface);
    final size = articleFontSize(prefs.typeStep);
    final base = TextStyle(
      fontSize: size,
      height: 1.6,
      color: c.fg,
      fontFamily: face.families.firstOrNull,
      fontFamilyFallback: face.families,
      fontWeight: prefs.bold ? FontWeight.w600 : FontWeight.w400,
    );
    final mono = TextStyle(fontFamily: 'monospace', fontFamilyFallback: const ['Menlo', 'Courier'], fontSize: size * 0.82, color: c.fg);
    final sheet = MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
      p: base,
      listBullet: base,
      h1: base.copyWith(fontSize: size * 1.6, fontWeight: FontWeight.w800, height: 1.25),
      h2: base.copyWith(fontSize: size * 1.35, fontWeight: FontWeight.w700, height: 1.3),
      h3: base.copyWith(fontSize: size * 1.15, fontWeight: FontWeight.w700),
      h4: base.copyWith(fontWeight: FontWeight.w700),
      a: base.copyWith(color: c.accent, decoration: TextDecoration.underline),
      code: mono.copyWith(backgroundColor: c.card),
      codeblockDecoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(8)),
      codeblockPadding: const EdgeInsets.all(12),
      blockquote: base.copyWith(fontStyle: FontStyle.italic, color: c.muted),
      blockquoteDecoration: BoxDecoration(border: Border(left: BorderSide(color: c.accent, width: 3))),
      blockquotePadding: const EdgeInsets.only(left: 14),
      horizontalRuleDecoration: BoxDecoration(border: Border(top: BorderSide(color: c.line))),
      blockSpacing: size * 0.9,
      tableBody: base.copyWith(fontSize: size * 0.85),
      tableHead: base.copyWith(fontSize: size * 0.85, fontWeight: FontWeight.w700),
      tableBorder: TableBorder.all(color: c.line),
    );
    return MarkdownBody(
      data: prefs.bionic ? bionicMarkdown(markdown) : markdown,
      styleSheet: sheet,
      onTapLink: (_, href, _) {
        if (href != null) openLink(context, href);
      },
      imageBuilder: (uri, _, _) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: NetImage(uri.toString(), fit: BoxFit.contain),
      ),
    );
  }
}
