import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/http/client.dart';
import '../../../shared/providers.dart';
import '../domain/account.dart';
import '../../reading/infrastructure/reading_repository.dart';
import '../infrastructure/account_repository.dart';

/// The signed-in reader, or null when anonymous.
final meProvider = FutureProvider<User?>((ref) async {
  if (!ref.watch(signedInProvider)) return null;
  return ref.watch(accountRepositoryProvider).me();
});

final publicConfigProvider = FutureProvider((ref) => ref.watch(accountRepositoryProvider).config());

final sessionProvider = Provider((ref) => SessionService(ref));

class SessionService {
  SessionService(this.ref);
  final Ref ref;

  AccountRepository get _repo => ref.read(accountRepositoryProvider);

  void store(Session s) {
    ref.read(tokenStoreProvider).set(StoredToken(s.token, s.expiresAt));
    ref.invalidate(meProvider);
  }

  /// Returns the MFA token when a second factor is needed, null once signed in.
  Future<String?> login(String login, String password) async {
    final r = await _repo.login(login, password);
    switch (r) {
      case LoggedIn(:final session):
        store(session);
        return null;
      case MfaRequired(:final mfaToken):
        return mfaToken;
    }
  }

  Future<void> loginMfa(String mfaToken, String code) async => store(await _repo.loginMfa(mfaToken, code));

  Future<void> register({required String username, required String email, required String password, String? captcha}) async =>
      store(await _repo.register(username: username, email: email, password: password, captchaToken: captcha));

  Future<void> logout() async {
    await _repo.logout();
    ref.read(tokenStoreProvider).set(null);
    ref.read(offlineCacheProvider).clear(); // feeds may hold private items
  }

  Future<User> updateProfile({required String displayName, required String bio, required String avatarUrl}) async {
    final u = await _repo.updateProfile(displayName: displayName, bio: bio, avatarUrl: avatarUrl);
    ref.invalidate(meProvider);
    return u;
  }
}
