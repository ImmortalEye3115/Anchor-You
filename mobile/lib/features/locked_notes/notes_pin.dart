import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/dio_provider.dart';
import '../../core/session/active_user_id_provider.dart';
import '../../core/storage/secure_storage_provider.dart';
import '../../core/storage/storage_keys.dart';
import 'saved_secret.dart';

const fewestPinDigits = 4;
const mostPinDigits = 12;

/// What to give before the PIN is set anew.
enum PinProof { password, pin, signIn }

@immutable
class PinStatus {
  const PinStatus({
    this.isSet = false,
    this.isFallback = false,
    this.wasOffered = false,
    this.proof,
  });

  PinStatus.fromJson(Map<Object?, Object?> json)
    : isSet = json['isSet'] == true,
      isFallback = json['isFallback'] == true,
      wasOffered = json['wasOffered'] == true,
      proof = PinProof.values.asNameMap()[json['proof']];

  final bool isSet;

  /// Asked for in place of the password.
  final bool isFallback;

  /// Locking a first note has said that there can be a PIN.
  final bool wasOffered;
  final PinProof? proof;

  Map<String, Object?> toJson() => {
    'isSet': isSet,
    'isFallback': isFallback,
    'wasOffered': wasOffered,
    'proof': proof?.name,
  };
}

enum FallbackWay { password, pin, none }

/// What opens locked notes on a phone without a lock of its own. An account
/// without a password only has the PIN.
FallbackWay fallbackWay(PinStatus pin, {required bool hasPassword}) {
  if (!hasPassword) return pin.isSet ? FallbackWay.pin : FallbackWay.none;
  return pin.isSet && pin.isFallback ? FallbackWay.pin : FallbackWay.password;
}

enum PinResult {
  right,
  wrong,

  /// Too many wrong ones; `seconds` says how long to wait.
  wait,

  /// Another device removed it or went back to the password.
  notInUse,

  /// The server can't be reached, and this phone never saw the PIN.
  unknown,
  failed,
}

typedef PinAnswer = ({PinResult result, int seconds});

PinAnswer _answer(PinResult result, [int seconds = 0]) =>
    (result: result, seconds: seconds);

/// As on the server: five tries, then longer and longer waits.
@visibleForTesting
int secondsAfter(int failures) =>
    failures < 5 ? 0 : min(300, 30 * (1 << min(failures - 5, 4)));

final notesPinProvider = AsyncNotifierProvider<NotesPin, PinStatus>(
  NotesPin.new,
);

/// The PIN for locked notes, one for the whole account. The server checks it;
/// what this phone needs to go without a connection is kept here.
class NotesPin extends AsyncNotifier<PinStatus> {
  static const _path = '/api/notes-pin';

  @visibleForTesting
  DateTime Function() clock = DateTime.now;

  String? get _userId => ref.read(activeUserIdProvider);

  SavedSecret get _saved => SavedSecret(
    ref.read(secureStorageProvider),
    StorageKeys.notesPin,
    _userId,
  );

  @override
  Future<PinStatus> build() async {
    final userId = ref.watch(activeUserIdProvider);
    if (userId == null) return const PinStatus();
    final kept = await _read(StorageKeys.notesPinStatus);
    if (ref.mounted) unawaited(refresh());
    return kept == null ? const PinStatus() : PinStatus.fromJson(kept);
  }

  /// False when the server couldn't say.
  Future<bool> refresh() async {
    if (_userId == null) return false;
    try {
      return await _take(await ref.read(dioProvider).get<Object?>(_path));
    } on DioException {
      return false;
    }
  }

  /// What the server says now; null when it couldn't.
  Future<PinStatus?> fetch() async =>
      await refresh() && ref.mounted ? state.value : null;

  Future<PinAnswer> check(String pin) async {
    try {
      await ref
          .read(dioProvider)
          .post<Object?>('$_path/verify', data: {'pin': pin});
    } on DioException catch (error) {
      final answer = _refusalOf(error);
      if (answer.result == PinResult.unknown) return _checkHere(pin);
      if (answer.result == PinResult.notInUse) await refresh();
      return answer;
    }
    if (ref.mounted) {
      await _saved.keep(pin);
      await _write(StorageKeys.notesPinTries, null);
    }
    return _answer(PinResult.right);
  }

  Future<PinAnswer> set(String pin, {String? proof}) async {
    final answer = await _change(
      (dio) => dio.put<Object?>(_path, data: {'pin': pin, ..._given(proof)}),
    );
    if (answer.result == PinResult.right && ref.mounted) {
      await _saved.keep(pin);
      await _write(StorageKeys.notesPinTries, null);
    }
    return answer;
  }

  Future<PinAnswer> remove({String? proof}) => _change(
    (dio) => dio.post<Object?>('$_path/remove', data: _given(proof)),
  );

  /// False when the server couldn't be told, and nothing changed.
  Future<bool> setFallback(bool isFallback) async {
    final before = state.value ?? const PinStatus();
    state = AsyncData(
      PinStatus.fromJson({...before.toJson(), 'isFallback': isFallback}),
    );
    final answer = await _change(
      (dio) => dio.patch<Object?>(_path, data: {'isFallback': isFallback}),
    );
    if (answer.result == PinResult.right) return true;
    if (ref.mounted) state = AsyncData(before);
    return false;
  }

  Future<void> markOffered() => _change(
    (dio) => dio.patch<Object?>(_path, data: {'wasOffered': true}),
  );

  Map<String, Object?> _given(String? proof) => switch (state.value?.proof) {
    PinProof.password => {'password': proof},
    PinProof.pin => {'currentPin': proof},
    _ => {},
  };

  Future<PinAnswer> _change(
    Future<Response<Object?>> Function(Dio dio) send,
  ) async {
    try {
      final isTaken = await _take(await send(ref.read(dioProvider)));
      return _answer(isTaken ? PinResult.right : PinResult.failed);
    } on DioException catch (error) {
      final answer = _refusalOf(error);
      if (answer.result == PinResult.notInUse) await refresh();
      return answer;
    }
  }

  PinAnswer _refusalOf(DioException error) {
    final response = error.response;
    if (response == null) return _answer(PinResult.unknown);
    final data = response.data;
    return switch (response.statusCode) {
      HttpStatus.forbidden => _answer(PinResult.wrong),
      HttpStatus.conflict => _answer(PinResult.notInUse),
      HttpStatus.tooManyRequests => _answer(
        PinResult.wait,
        data is Map && data['retryAfter'] is int
            ? data['retryAfter'] as int
            : 30,
      ),
      _ => _answer(PinResult.failed),
    };
  }

  Future<bool> _take(Response<Object?> response) async {
    final data = response.data;
    if (!ref.mounted || data is! Map) return false;
    final status = PinStatus.fromJson(data);
    state = AsyncData(status);
    await _write(StorageKeys.notesPinStatus, status.toJson());
    if (!status.isSet && ref.mounted) await _saved.forget();
    return true;
  }

  Future<PinAnswer> _checkHere(String pin) async {
    final tries = await _read(StorageKeys.notesPinTries);
    final now = clock().millisecondsSinceEpoch;
    final left = (tries?['waitUntil'] as int? ?? 0) - now;
    if (left > 0) return _answer(PinResult.wait, (left / 1000).ceil());
    final isRight = await _saved.matches(pin);
    if (isRight == null) return _answer(PinResult.unknown);
    if (isRight) {
      await _write(StorageKeys.notesPinTries, null);
      return _answer(PinResult.right);
    }
    final failures = (tries?['failures'] as int? ?? 0) + 1;
    final wait = secondsAfter(failures);
    await _write(StorageKeys.notesPinTries, {
      'failures': failures,
      'waitUntil': now + wait * 1000,
    });
    return wait == 0
        ? _answer(PinResult.wrong)
        : _answer(PinResult.wait, wait);
  }

  /// Null for another account's, or none.
  Future<Map<String, Object?>?> _read(String key) async {
    try {
      final kept = await ref.read(secureStorageProvider).read(key: key);
      if (kept == null) return null;
      final value = jsonDecode(kept) as Map<String, Object?>;
      return value['user'] == _userId ? value : null;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<void> _write(String key, Map<String, Object?>? value) async {
    final storage = ref.read(secureStorageProvider);
    try {
      if (value == null) return await storage.delete(key: key);
      await storage.write(
        key: key,
        value: jsonEncode({'user': _userId, ...value}),
      );
    } on PlatformException {
      // Only needed without a connection.
    } on MissingPluginException {
      // As above.
    }
  }
}
