import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/session/active_user_id_provider.dart';
import '../../core/storage/secure_storage_provider.dart';
import '../../core/storage/storage_keys.dart';
import '../auth/data/remote/auth_service.dart';
import '../auth/domain/auth_failure.dart';
import 'saved_secret.dart';

final accountPasswordProvider = Provider<AccountPassword>(
  (ref) => AccountPassword(
    ref.watch(authServiceProvider),
    ref.watch(secureStorageProvider),
    ref.watch(activeUserIdProvider),
  ),
);

enum PasswordAnswer {
  right,
  wrong,

  /// The server can't be reached, and this phone never saw the password.
  unknown,
}

/// The password of the account, which opens locked notes on a phone that has
/// no lock of its own. The server checks it.
class AccountPassword {
  AccountPassword(
    this._auth,
    FlutterSecureStorage storage,
    String? userId,
  ) : _saved = SavedSecret(storage, StorageKeys.lockPassword, userId);

  final AuthService _auth;
  final SavedSecret _saved;

  Future<PasswordAnswer> check(String password) async {
    try {
      if (!await _auth.verifyPassword(password)) return PasswordAnswer.wrong;
    } on UnreachableFailure {
      return switch (await _saved.matches(password)) {
        true => PasswordAnswer.right,
        false => PasswordAnswer.wrong,
        null => PasswordAnswer.unknown,
      };
    }
    await _saved.keep(password);
    return PasswordAnswer.right;
  }
}
