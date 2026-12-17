import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;

/// Build-time configuration, passed with `--dart-define`.
/// API_URL: gateway origin without `/api`, e.g. http://192.168.1.10:8080.
const _apiUrl = String.fromEnvironment('API_URL');
const _webUrl = String.fromEnvironment('WEB_URL');
const turnstileSiteKey = String.fromEnvironment('TURNSTILE_SITE_KEY');

/// Feature flag: crash-safe local copies of unsaved stories. `--dart-define=LOCAL_DRAFTS=0` disables it.
const localDrafts = String.fromEnvironment('LOCAL_DRAFTS', defaultValue: '1') != '0';

String _trim(String s) => s.replaceAll(RegExp(r'/+$'), '');

/// The Android emulator reaches the host machine at 10.0.2.2, not localhost.
String get apiOrigin {
  if (_apiUrl.isNotEmpty) return _trim(_apiUrl);
  return !kIsWeb && defaultTargetPlatform == TargetPlatform.android ? 'http://10.0.2.2:8080' : 'http://localhost:8080';
}

String get apiBase => '$apiOrigin/api';

/// Public site (web client) used for share links.
String get webOrigin => _webUrl.isNotEmpty ? _trim(_webUrl) : apiOrigin;

final _scheme = RegExp(r'^[a-z][a-z0-9+.-]*:', caseSensitive: false);

/// Absolute URL for API-relative media paths ("/api/uploads/x" or "uploads/x").
String absoluteUrl(String? u) {
  if (u == null || u.isEmpty) return '';
  if (_scheme.hasMatch(u)) return u;
  return '$apiOrigin${u.startsWith('/') ? '' : '/'}$u';
}
