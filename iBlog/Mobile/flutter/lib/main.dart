import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'shared/http/token_store.dart';
import 'shared/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final (prefs, tokens, _) = await (
    SharedPreferences.getInstance(),
    TokenStore.load(SecureTokenPersistence()),
    initializeDateFormatting(),
  ).wait;
  runApp(ProviderScope(
    retry: noRetry,
    overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      tokenStoreProvider.overrideWithValue(tokens),
    ],
    child: const IBlogApp(),
  ));
}
