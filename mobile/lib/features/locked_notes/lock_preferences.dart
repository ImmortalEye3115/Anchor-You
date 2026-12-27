import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/dio_provider.dart';
import '../../core/session/active_user_id_provider.dart';
import '../../core/storage/preferences_repository.dart';
import 'locked_notes.dart';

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

/// What a note starts with when it is locked: the account's choice, with a
/// copy on this phone for when the server is out of reach.
final lockDefaultsProvider = AsyncNotifierProvider<LockDefaults, LockOptions>(
  LockDefaults.new,
);

class LockDefaults extends AsyncNotifier<LockOptions> {
  static const _path = '/api/preferences';
  static const _title = 'lockShowsTitle';
  static const _searchable = 'lockIsSearchable';

  @override
  Future<LockOptions> build() async {
    final userId = ref.watch(activeUserIdProvider);
    final saved = await ref
        .read(preferencesRepositoryProvider)
        .getLockDefaults();
    if (userId != null) unawaited(refresh());
    return LockOptions(
      showsTitle: saved?.showsTitle ?? false,
      isSearchable: saved?.isSearchable ?? false,
    );
  }

  Future<void> refresh() async {
    try {
      final response = await ref
          .read(dioProvider)
          .get<Object?>(_path);
      final data = response.data;
      if (!ref.mounted || data is! Map) return;
      await _keep(
        LockOptions(
          showsTitle: data[_title] == true,
          isSearchable: data[_searchable] == true,
        ),
      );
    } on DioException {
      // Offline, or a server without this; the copy here stays.
    }
  }

  /// False when the server couldn't be told, and nothing changed.
  Future<bool> change(LockOptions options) async {
    final before = state.value ?? const LockOptions();
    state = AsyncData(options);
    try {
      await ref
          .read(dioProvider)
          .patch<void>(
            _path,
            data: {
              _title: options.showsTitle,
              _searchable: options.isSearchable,
            },
          );
    } on DioException {
      if (ref.mounted) state = AsyncData(before);
      return false;
    }
    if (ref.mounted) await _keep(options);
    return true;
  }

  Future<void> _keep(LockOptions options) async {
    state = AsyncData(options);
    await ref
        .read(preferencesRepositoryProvider)
        .setLockDefaults(
          showsTitle: options.showsTitle,
          isSearchable: options.isSearchable,
        );
  }
}
