import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/session/active_user_id_provider.dart';
import '../../core/storage/secure_storage_provider.dart';
import '../../core/storage/storage_keys.dart';
import '../auth/data/remote/auth_service.dart';
import '../auth/domain/auth_failure.dart';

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
/// no lock of its own. The server checks it. What it said yes to is kept as a
/// salted hash, so the notes also open without a connection.
class AccountPassword {
  const AccountPassword(this._auth, this._storage, this._userId);

  final AuthService _auth;
  final FlutterSecureStorage _storage;
  final String? _userId;

  Future<PasswordAnswer> check(String password) async {
    try {
      if (!await _auth.verifyPassword(password)) return PasswordAnswer.wrong;
    } on UnreachableFailure {
      return _checkHere(password);
    }
    final random = Random.secure();
    final salt = [for (var i = 0; i < 16; i++) random.nextInt(256)];
    await _storage.write(
      key: StorageKeys.lockPassword,
      value: jsonEncode({
        'user': _userId,
        'salt': base64Encode(salt),
        'hash': await _hashOf(password, salt),
      }),
    );
    return PasswordAnswer.right;
  }

  Future<PasswordAnswer> _checkHere(String password) async {
    final saved = await _storage.read(key: StorageKeys.lockPassword);
    if (saved == null) return PasswordAnswer.unknown;
    if (jsonDecode(saved) case {
      'user': final String user,
      'salt': final String salt,
      'hash': final String hash,
    } when user == _userId) {
      return await _hashOf(password, base64Decode(salt)) == hash
          ? PasswordAnswer.right
          : PasswordAnswer.wrong;
    }
    return PasswordAnswer.unknown;
  }

  static Future<String> _hashOf(String password, List<int> salt) =>
      Isolate.run(() => base64Encode(stretchPassword(password, salt)));
}

/// PBKDF2 with HMAC-SHA-256, for one block.
@visibleForTesting
List<int> stretchPassword(
  String password,
  List<int> salt, {
  int rounds = 50000,
}) {
  final hmac = Hmac(sha256, utf8.encode(password));
  var block = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
  final result = [...block];
  for (var round = 1; round < rounds; round++) {
    block = hmac.convert(block).bytes;
    for (var i = 0; i < result.length; i++) {
      result[i] ^= block[i];
    }
  }
  return result;
}
