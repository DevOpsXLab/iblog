import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/http/client.dart';
import '../../../shared/providers.dart';
import '../domain/account.dart';

final accountRepositoryProvider = Provider((ref) => AccountRepository(ref.watch(httpProvider)));

class AccountRepository {
  AccountRepository(this.http);
  final HttpClient http;

  Future<LoginResult> login(String login, String password) => http.send(
        '/auth/login',
        'POST',
        (b) => dataObj(b, LoginResult.fromJson),
        body: {'login': login.trim(), 'password': password},
        noRefresh: true,
      );

  Future<Session> loginMfa(String mfaToken, String code) => http.send(
        '/auth/login/2fa',
        'POST',
        (b) => dataObj(b, Session.fromJson),
        body: {'mfa_token': mfaToken, 'code': code.trim()},
        noRefresh: true,
      );

  /// `website` is the honeypot and must stay empty.
  Future<Session> register({
    required String username,
    required String email,
    required String password,
    String? captchaToken,
  }) =>
      http.send(
        '/auth/register',
        'POST',
        (b) => dataObj(b, Session.fromJson),
        body: {
          'username': username.trim(),
          'email': email.trim(),
          'password': password,
          'captcha_token': ?captchaToken,
          'website': '',
        },
        noRefresh: true,
      );

  Future<void> logout() => http.call('/auth/logout', method: 'POST', noRefresh: true).then((_) {}, onError: (_) {});

  Future<User> me() => http.get('/me', (b) => dataObj(b, User.fromJson));

  Future<User> updateProfile({required String displayName, required String bio, required String avatarUrl}) => http.send(
        '/me',
        'PATCH',
        (b) => dataObj(b, User.fromJson),
        body: {'display_name': displayName, 'bio': bio, 'avatar_url': avatarUrl},
      );

  /// GET /config: deployment switches the client needs (CAPTCHA key, analytics).
  Future<({String captchaSiteKey, bool analytics})> config() => http.get(
        '/config',
        (b) {
          final d = asMap(dataOf(b));
          return (captchaSiteKey: asStr(d['captcha_site_key']), analytics: asBool(d['analytics']));
        },
      );
}
