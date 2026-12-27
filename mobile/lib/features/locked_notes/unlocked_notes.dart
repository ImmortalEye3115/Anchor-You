import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/session/active_user_id_provider.dart';
import 'lock_preferences.dart';
import 'screen_lock.dart';

/// The locked notes someone proved they may read. They all lock again once
/// nobody has used the app for a while, and none outlives the app.
final unlockedNotesProvider = NotifierProvider<UnlockedNotes, Set<String>>(
  UnlockedNotes.new,
);

/// True for the last moments before the unlocked notes lock.
final isLockingSoonProvider = NotifierProvider<LockingSoon, bool>(
  LockingSoon.new,
);

class LockingSoon extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool isSoon) => state = isSoon;
}

/// Notes that were just locked, while their page is still closing.
final closingNotesProvider = NotifierProvider<ClosingNotes, Set<String>>(
  ClosingNotes.new,
);

class ClosingNotes extends Notifier<Set<String>> {
  static const _closingTime = Duration(seconds: 1);

  @override
  Set<String> build() => const {};

  void add(String noteId) {
    state = {...state, noteId};
    Timer(_closingTime, () {
      if (ref.mounted) state = {...state}..remove(noteId);
    });
  }
}

class UnlockedNotes extends Notifier<Set<String>> {
  static const warningTime = Duration(seconds: 30);

  final Set<String> _onScreen = {};
  DateTime _usedAt = DateTime(0);
  Timer? _timer;

  @override
  Set<String> build() {
    // Someone else signing in starts with everything locked.
    ref.watch(activeUserIdProvider);
    _onScreen.clear();
    // Timers may stand still while the app is away, so the clock decides.
    final lifecycle = AppLifecycleListener(onResume: used);
    ref.onDispose(() {
      lifecycle.dispose();
      _timer?.cancel();
    });
    return const {};
  }

  @visibleForTesting
  DateTime Function() clock = DateTime.now;

  void unlock(String noteId) {
    _usedAt = clock();
    state = {...state, noteId};
    checkTime();
  }

  void relock(String noteId) {
    if (!state.contains(noteId)) return;
    state = {...state}..remove(noteId);
    checkTime();
  }

  void relockAll() {
    if (state.isNotEmpty) state = const {};
    checkTime();
  }

  /// Someone is using the app: the wait before it locks starts again.
  void used() {
    if (state.isEmpty) return;
    // Coming back after the time was over is not use of what was open.
    if (_left() > Duration.zero) _usedAt = clock();
    if (_left() <= Duration.zero || ref.read(isLockingSoonProvider)) checkTime();
  }

  /// A locked note that is on screen stays out of screenshots.
  void opened(String noteId) {
    if (_onScreen.add(noteId)) _keepPrivate();
  }

  void left(String noteId) {
    if (_onScreen.remove(noteId)) _keepPrivate();
  }

  void _keepPrivate() => unawaited(
    ref.read(screenLockProvider).setPrivate(_onScreen.isNotEmpty),
  );

  Duration _left() =>
      ref.read(lockAfterProvider) - clock().difference(_usedAt);

  /// Locks everything when the time is over, and warns before.
  void checkTime() {
    _timer?.cancel();
    _timer = null;
    if (state.isEmpty) return _setSoon(false);
    final left = _left();
    if (left <= Duration.zero) return relockAll();
    final isSoon = left <= warningTime;
    _setSoon(isSoon);
    _timer = Timer(isSoon ? left : left - warningTime, checkTime);
  }

  void _setSoon(bool isSoon) {
    if (ref.read(isLockingSoonProvider) == isSoon) return;
    ref.read(isLockingSoonProvider.notifier).set(isSoon);
  }
}
