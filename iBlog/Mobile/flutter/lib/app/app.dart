import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../contexts/preferences/domain/reading.dart';
import '../shared/providers.dart';
import '../shared/ui/theme.dart';
import 'router.dart';

class IBlogApp extends ConsumerWidget {
  const IBlogApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(readingPrefsProvider);
    final lang = ref.watch(langProvider);
    return MaterialApp.router(
      title: 'iBlog',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(paletteOf(prefs.palette)),
      routerConfig: ref.watch(routerProvider),
      locale: Locale(lang),
      supportedLocales: const [Locale('uz'), Locale('ru'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
