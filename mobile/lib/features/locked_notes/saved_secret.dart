import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// A password or PIN that the server said yes to, kept as a salted hash so it
/// also works without a connection.
class SavedSecret {
  const SavedSecret(this._storage, this._key, this._userId);

  final FlutterSecureStorage _storage;
  final String _key;
  final String? _userId;

  Future<void> keep(String secret) async {
    final random = Random.secure();
    final salt = [for (var i = 0; i < 16; i++) random.nextInt(256)];
    await _storage.write(
      key: _key,
      value: jsonEncode({
        'user': _userId,
        'salt': base64Encode(salt),
        'hash': await _hashOf(secret, salt),
      }),
    );
  }

  Future<void> forget() => _storage.delete(key: _key);

  /// Null when this phone never saw one of this account.
  Future<bool?> matches(String secret) async {
    final saved = await _storage.read(key: _key);
    if (saved == null) return null;
    if (jsonDecode(saved) case {
      'user': final String user,
      'salt': final String salt,
      'hash': final String hash,
    } when user == _userId) {
      return await _hashOf(secret, base64Decode(salt)) == hash;
    }
    return null;
  }

  static Future<String> _hashOf(String secret, List<int> salt) =>
      Isolate.run(() => base64Encode(stretchPassword(secret, salt)));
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
