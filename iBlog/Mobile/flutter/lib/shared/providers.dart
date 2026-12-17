import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../contexts/preferences/domain/reading.dart';
import 'http/client.dart';
import 'i18n/i18n.dart';

/// No automatic retries: a failed load shows its error (404, 403...) at once,
/// and screens offer "Try again" instead of spinning.
Duration? noRetry(int retryCount, Object error) => null;

/// Overridden in main() with the loaded instance.
final sharedPrefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('sharedPrefsProvider'));

/// Overridden in main() with the token loaded from secure storage.
final tokenStoreProvider = Provider<TokenStore>((ref) => throw UnimplementedError('tokenStoreProvider'));

/// The current bearer token; rebuilds dependants on sign in / sign out.
final tokenProvider = NotifierProvider<TokenNotifier, StoredToken?>(TokenNotifier.new);

class TokenNotifier extends Notifier<StoredToken?> {
  @override
  StoredToken? build() {
    final store = ref.watch(tokenStoreProvider);
    void listener() => state = store.value;
    store.addListener(listener);
    ref.onDispose(() => store.removeListener(listener));
    return store.value;
  }
}

final signedInProvider = Provider<bool>((ref) => ref.watch(tokenProvider) != null);

const _langKey = 'iblog.lang';

final langProvider = NotifierProvider<LangNotifier, String>(LangNotifier.new);

class LangNotifier extends Notifier<String> {
  @override
  String build() {
    final saved = ref.watch(sharedPrefsProvider).getString(_langKey);
    return pickLang(saved ?? ui.PlatformDispatcher.instance.locale.languageCode);
  }

  void set(String l) {
    state = pickLang(l);
    ref.read(sharedPrefsProvider).setString(_langKey, state);
  }
}

typedef T = String Function(String key, [Map<String, Object> vars]);

/// `t('key', {'n': 3})` in the current language.
final tProvider = Provider<T>((ref) {
  final lang = ref.watch(langProvider);
  return (key, [vars = const {}]) => translate(lang, key, vars);
});

final httpProvider = Provider<HttpClient>((ref) {
  final store = ref.watch(tokenStoreProvider);
  return HttpClient(tokens: store, locale: () => ref.read(langProvider));
});

/// null: not asked. "necessary": app storage only. "all": also anonymous analytics.
final consentProvider = NotifierProvider<ConsentNotifier, String?>(ConsentNotifier.new);

class ConsentNotifier extends Notifier<String?> {
  static const key = 'iblog.consent';
  @override
  String? build() {
    final v = ref.watch(sharedPrefsProvider).getString(key);
    return v == 'all' || v == 'necessary' ? v : null;
  }

  void set(String v) {
    state = v;
    final sp = ref.read(sharedPrefsProvider);
    sp.setString(key, v);
    if (v != 'all') sp.remove('iblog.visitor');
  }
}

final readingPrefsProvider = NotifierProvider<ReadingPrefsNotifier, ReadingPrefs>(ReadingPrefsNotifier.new);

class ReadingPrefsNotifier extends Notifier<ReadingPrefs> {
  static const key = 'iblog.reading';
  @override
  ReadingPrefs build() {
    final raw = ref.watch(sharedPrefsProvider).getString(key);
    try {
      return ReadingPrefs.normalize(raw == null ? null : jsonDecode(raw));
    } catch (_) {
      return ReadingPrefs.defaults;
    }
  }

  void update(ReadingPrefs Function(ReadingPrefs) f) {
    state = f(state);
    ref.read(sharedPrefsProvider).setString(key, jsonEncode(state.toJson()));
  }
}
