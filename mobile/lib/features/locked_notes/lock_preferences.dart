import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/preferences_repository.dart';

const lockAfterChoices = [
  Duration(minutes: 1),
  Duration(minutes: 5),
  Duration(minutes: 10),
  Duration(minutes: 30),
];

/// How long unlocked notes stay open on this phone without anyone using it.
final lockAfterProvider = NotifierProvider<LockAfter, Duration>(LockAfter.new);

class LockAfter extends Notifier<Duration> {
  @override
  Duration build() {
    unawaited(_load());
    return const Duration(minutes: 10);
  }

  Future<void> _load() async {
    try {
      final minutes = await ref
          .read(preferencesRepositoryProvider)
          .getLockAfterMinutes();
      if (!ref.mounted || minutes == null) return;
      final saved = Duration(minutes: minutes);
      if (lockAfterChoices.contains(saved)) state = saved;
    } on PlatformException {
      // Keeps ten minutes.
    } on MissingPluginException {
      // As above.
    }
  }

  Future<void> set(Duration lockAfter) async {
    state = lockAfter;
    await ref
        .read(preferencesRepositoryProvider)
        .setLockAfterMinutes(lockAfter.inMinutes);
  }
}
