import 'dart:convert';

import '../../../shared/http/page.dart';

class User {
  const User({
    required this.id,
    required this.username,
    this.email = '',
    this.emailVerified = false,
    this.displayName = '',
    this.bio = '',
    this.avatarUrl = '',
    this.roles = const [],
    this.createdAt = '',
  });

  factory User.fromJson(Map<String, dynamic> j) => User(
        id: asInt(j['id']),
        username: asStr(j['username']),
        email: asStr(j['email']),
        emailVerified: asBool(j['email_verified']),
        displayName: asStr(j['display_name']),
        bio: asStr(j['bio']),
        avatarUrl: asStr(j['avatar_url']),
        roles: asStrings(j['roles']),
        createdAt: asStr(j['created_at']),
      );

  final int id;
  final String username, email;
  final bool emailVerified;
  final String displayName, bio, avatarUrl;
  final List<String> roles;
  final String createdAt;

  String get name => displayName.trim().isEmpty ? username : displayName.trim();
}

class Session {
  const Session(this.token, this.expiresAt, this.user);

  factory Session.fromJson(Map<String, dynamic> j) {
    final token = asStr(j['token']);
    if (token.isEmpty) throw const FormatException('empty token');
    return Session(token, asStr(j['expires_at']), User.fromJson(asMap(j['user'])));
  }

  final String token;
  final String expiresAt;
  final User user;
}

/// POST /auth/login answers with a session, or asks for a second factor.
sealed class LoginResult {
  const LoginResult();

  static LoginResult fromJson(Map<String, dynamic> j) {
    if (j['mfa_required'] == true) {
      final t = asStr(j['mfa_token']);
      if (t.isEmpty) throw const FormatException('empty mfa_token');
      return MfaRequired(t);
    }
    return LoggedIn(Session.fromJson(j));
  }
}

class LoggedIn extends LoginResult {
  const LoggedIn(this.session);
  final Session session;
}

class MfaRequired extends LoginResult {
  const MfaRequired(this.mfaToken);
  final String mfaToken;
}

int _bytes(String s) => utf8.encode(s).length;

/// Form validators; same rules as POST /auth/register. null means valid.
abstract final class Validate {
  static String? required(String? v) => (v ?? '').trim().isEmpty ? 'Required' : null;

  static String? username(String? v) =>
      RegExp(r'^[A-Za-z0-9_]{3,32}$').hasMatch((v ?? '').trim()) ? null : '3–32 letters, digits or _';

  static String? email(String? v) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch((v ?? '').trim()) ? null : 'Enter a valid email';

  static String? newPassword(String? v) {
    final n = _bytes(v ?? '');
    if (n < 8) return 'At least 8 characters';
    if (n > 72) return 'Too long';
    return null;
  }

  /// TOTP (6 digits) or a backup code.
  static String? code(String? v) =>
      RegExp(r'^[A-Za-z0-9-]{6,20}$').hasMatch((v ?? '').trim()) ? null : 'Enter your 6-digit code';
}
