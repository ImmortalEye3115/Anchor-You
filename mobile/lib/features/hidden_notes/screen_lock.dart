import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final screenLockProvider = Provider<ScreenLock>((ref) => const ScreenLock());

/// The phone's own lock: a fingerprint, a face, or the PIN behind them.
class ScreenLock {
  const ScreenLock();

  static const _channel = MethodChannel('anchor/screen_lock');

  /// False while the phone has no lock set up.
  Future<bool> isAvailable() => _ask('isAvailable');

  Future<bool> confirm(String title) => _ask('confirm', {'title': title});

  /// Keeps the app out of screenshots and the recent apps list.
  Future<void> setPrivate(bool isPrivate) => _ask('setPrivate', isPrivate);

  Future<bool> _ask(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<bool>(method, arguments) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
