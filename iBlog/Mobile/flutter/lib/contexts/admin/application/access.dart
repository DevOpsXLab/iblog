import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/providers.dart';
import '../domain/admin.dart';
import '../infrastructure/admin_repository.dart';

/// The signed-in account's admin permissions; none when anonymous or when
/// the guard call fails (the client app still works).
final adminAccessProvider = FutureProvider<PermissionSet>((ref) async {
  if (!ref.watch(signedInProvider)) return PermissionSet.none;
  try {
    return await ref.watch(adminRepositoryProvider).permissions();
  } catch (_) {
    return PermissionSet.none;
  }
});

/// Which app an admin sees: "admin" (default for admins) or "client".
final appModeProvider = NotifierProvider<AppModeNotifier, String>(AppModeNotifier.new);

class AppModeNotifier extends Notifier<String> {
  static const key = 'iblog.appMode';
  @override
  String build() => ref.watch(sharedPrefsProvider).getString(key) == 'client' ? 'client' : 'admin';

  void set(String mode) {
    state = mode == 'client' ? 'client' : 'admin';
    ref.read(sharedPrefsProvider).setString(key, state);
  }
}
