import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/http/client.dart';
import '../../../shared/providers.dart';
import '../../identity/domain/account.dart';
import '../../reading/domain/post.dart';
import '../domain/account.dart';

final accountSecurityRepositoryProvider = Provider((ref) => AccountSecurityRepository(ref.watch(httpProvider)));

String _e(String s) => Uri.encodeComponent(s);
String _on(bool on) => on ? 'POST' : 'DELETE';

class AccountSecurityRepository {
  AccountSecurityRepository(this.http);
  final HttpClient http;

  Future<void> forgot(String email) =>
      http.call('/auth/forgot-password', method: 'POST', body: {'email': email.trim()}, noRefresh: true);
  Future<void> reset(String token, String password) =>
      http.call('/auth/reset-password', method: 'POST', body: {'token': token, 'password': password}, noRefresh: true);
  Future<void> verifyEmail(String code) =>
      http.call('/auth/verify-email', method: 'POST', body: {'code': code}, noRefresh: true);
  Future<void> resendVerification() => http.call('/me/verify-email', method: 'POST');
  Future<void> unsubscribe(String s, String a, String sig) =>
      http.call('/unsubscribe', method: 'POST', query: {'s': s, 'a': a, 'sig': sig}, noRefresh: true);

  /// Changing the password rotates the session.
  Future<Session> changePassword(String oldPassword, String newPassword) => http.send(
        '/me/password',
        'PUT',
        (b) => dataObj(b, Session.fromJson),
        body: {'old_password': oldPassword, 'new_password': newPassword},
      );
  Future<void> deleteAccount(String password) => http.call('/me', method: 'DELETE', body: {'password': password});
  Future<void> logoutAll() => http.call('/auth/logout-all', method: 'POST');

  Future<List<Device>> devices() => http.get('/me/sessions', (b) => dataList(b, Device.fromJson));
  Future<void> revokeDevice(String id) => http.call('/me/sessions/${_e(id)}', method: 'DELETE');

  Future<MfaStatus> mfa() => http.get('/me/2fa', (b) => dataObj(b, MfaStatus.fromJson));
  Future<({String secret, String otpauthUrl})> mfaSetup() => http.send('/me/2fa/setup', 'POST', (b) {
        final d = asMap(dataOf(b));
        return (secret: asStr(d['secret']), otpauthUrl: asStr(d['otpauth_url']));
      });
  Future<List<String>> mfaEnable(String code) =>
      http.send('/me/2fa/enable', 'POST', (b) => parseBackupCodes(dataOf(b)), body: {'code': code.trim()});
  Future<void> mfaDisable(String password, String code) =>
      http.call('/me/2fa/disable', method: 'POST', body: {'password': password, 'code': code.trim()});
  Future<List<String>> mfaBackupCodes(String code) =>
      http.send('/me/2fa/backup-codes', 'POST', (b) => parseBackupCodes(dataOf(b)), body: {'code': code.trim()});

  Future<Paged<UserSummary>> blocks(PageRequest r) =>
      http.get('/me/blocks', (b) => Paged.parse(b, UserSummary.fromJson), query: r.query);
  Future<Paged<UserSummary>> mutes(PageRequest r) =>
      http.get('/me/mutes', (b) => Paged.parse(b, UserSummary.fromJson), query: r.query);
  Future<Paged<Hidden>> hidden(PageRequest r) => http.get('/me/hidden', (b) => Paged.parse(b, Hidden.fromJson), query: r.query);
  Future<void> hide(String kind, String target) => http.call('/me/hidden', method: 'POST', body: {'kind': kind, 'target': target});
  Future<void> unhide(String kind, String target) => http.call('/me/hidden/$kind/${_e(target)}', method: 'DELETE');

  Future<List<String>> followedTags() => http.get('/me/tags', (b) => asStrings(dataOf(b)));
  Future<void> followTag(String tag, bool on) => http.call('/tags/${_e(tag)}/follow', method: _on(on));
  Future<void> block(String u, bool on) => http.call('/users/${_e(u)}/block', method: _on(on));
  Future<void> mute(String u, bool on) => http.call('/users/${_e(u)}/mute', method: _on(on));
  Future<void> subscribe(String u, bool on) => http.call('/users/${_e(u)}/subscribe', method: _on(on));
  Future<Paged<UserSummary>> followers(String u, PageRequest r) =>
      http.get('/users/${_e(u)}/followers', (b) => Paged.parse(b, UserSummary.fromJson), query: r.query);
  Future<Paged<UserSummary>> following(String u, PageRequest r) =>
      http.get('/users/${_e(u)}/following', (b) => Paged.parse(b, UserSummary.fromJson), query: r.query);
}

final mfaStatusProvider = FutureProvider.autoDispose((ref) => ref.watch(accountSecurityRepositoryProvider).mfa());
final devicesProvider = FutureProvider.autoDispose((ref) => ref.watch(accountSecurityRepositoryProvider).devices());
final followedTagsProvider = FutureProvider.autoDispose((ref) async {
  if (!ref.watch(signedInProvider)) return <String>[];
  return ref.watch(accountSecurityRepositoryProvider).followedTags();
});
