import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class StoredToken {
  const StoredToken(this.token, this.expiresAt);
  final String token;
  final String expiresAt;

  Map<String, String> toJson() => {'token': token, 'expiresAt': expiresAt};
}

/// Where the token is persisted. Secure storage on device; memory in tests.
abstract class TokenPersistence {
  Future<String?> read();
  Future<void> write(String? value);
}

class SecureTokenPersistence implements TokenPersistence {
  static const _key = 'iblog.session';
  final _s = const FlutterSecureStorage();

  @override
  Future<String?> read() => _s.read(key: _key);

  @override
  Future<void> write(String? value) => value == null ? _s.delete(key: _key) : _s.write(key: _key, value: value);
}

class MemoryTokenPersistence implements TokenPersistence {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String? v) async => value = v;
}

/// Holds the bearer token. Memory is the source of truth; persistence mirrors
/// it so a reader stays signed in across launches.
class TokenStore extends ValueNotifier<StoredToken?> {
  TokenStore(this._persist, [super.initial]);
  final TokenPersistence _persist;

  static Future<TokenStore> load(TokenPersistence p) async {
    StoredToken? t;
    try {
      final raw = await p.read();
      if (raw != null) {
        final m = jsonDecode(raw);
        if (m is Map && m['token'] is String && m['expiresAt'] is String) t = StoredToken(m['token'], m['expiresAt']);
      }
    } catch (_) {
      // Corrupt or unreadable storage: start signed out.
    }
    return TokenStore(p, t);
  }

  StoredToken? get() => value;

  void set(StoredToken? t) {
    value = t;
    _persist.write(t == null ? null : jsonEncode(t.toJson())).catchError((_) {});
  }
}
