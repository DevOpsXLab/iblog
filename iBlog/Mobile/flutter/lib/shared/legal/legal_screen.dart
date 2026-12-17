import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// Privacy Policy and Terms of Use (template text exported from the RN app
/// into assets/legal.json; placeholders in [brackets] must be filled in).
final _legalProvider = FutureProvider((ref) async => jsonDecode(await rootBundle.loadString('assets/legal.json')) as Map<String, dynamic>);

class LegalScreen extends ConsumerWidget {
  const LegalScreen({super.key, required this.doc});

  /// "terms" or "privacy".
  final String doc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final t = ref.watch(tProvider);
    final c = context.c;
    return Scaffold(
      appBar: AppBar(),
      body: AsyncView(
        ref.watch(_legalProvider),
        data: (all) {
          final byLang = all[doc] as Map<String, dynamic>;
          final d = (byLang[lang] ?? byLang['en']) as Map<String, dynamic>;
          final sections = (d['sections'] as List).cast<Map<String, dynamic>>();
          return ListView(padding: const EdgeInsets.all(20), children: [
            Text(d['title'] as String, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(t('legal.updated', {'date': all['updated'] as String}), style: TextStyle(color: c.muted, fontSize: 13)),
            const SizedBox(height: 16),
            Text(d['intro'] as String, style: const TextStyle(height: 1.5)),
            for (final s in sections) ...[
              const SizedBox(height: 20),
              Text(s['h'] as String, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              for (final p in (s['p'] as List).cast<String>())
                Padding(padding: const EdgeInsets.only(top: 8), child: Text(p, style: const TextStyle(height: 1.5))),
            ],
          ]);
        },
      ),
    );
  }
}
