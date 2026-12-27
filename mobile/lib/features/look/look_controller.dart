import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/dio_provider.dart';
import '../../core/session/active_user_id_provider.dart';
import '../../core/storage/preferences_repository.dart';
import '../../core/theme/note_typography.dart';
import '../material_you/material_you_controller.dart';
import 'app_icon.dart';
import 'font_store.dart';
import 'look.dart';

/// Overridden in `main`, so the first frame already has the right look.
final initialLookProvider = Provider<LookState>((ref) => const LookState());

final lookControllerProvider = NotifierProvider<LookController, LookState>(
  LookController.new,
);

/// What the app's colors are built from; null for Anchor's original look.
final themeSeedProvider = Provider<Color?>((ref) {
  final wallpaper = ref.watch(
    materialYouControllerProvider.select((state) => state.seed),
  );
  final theme = ref.watch(
    lookControllerProvider.select((state) => state.theme),
  );
  return wallpaper ?? seedOf(theme);
});

enum FontUploadFailure { notAFont, failed }

class LookController extends Notifier<LookState> {
  static const _defaultsPath = '/api/preferences';
  static const _fontsPath = '/api/fonts';

  @override
  LookState build() {
    ref.listen(activeUserIdProvider, (_, userId) {
      if (userId != null) unawaited(refresh());
    });
    if (ref.read(activeUserIdProvider) != null) {
      unawaited(Future.microtask(refresh));
    }
    return ref.read(initialLookProvider);
  }

  /// Another device may have set a default or uploaded a font.
  Future<void> refresh() async {
    final userId = ref.read(activeUserIdProvider);
    if (userId == null) return;
    final dio = ref.read(dioProvider);
    try {
      final defaults = await dio.get<Object?>(_defaultsPath);
      final fonts = await dio.get<Object?>(_fontsPath);
      if (!ref.mounted || ref.read(activeUserIdProvider) != userId) return;
      final json = defaults.data;
      if (json is! Map || fonts.data is! List) return;
      final uploads = UploadedFont.listFrom(fonts.data);
      final isSamePerson = state.userId == null || state.userId == userId;
      await _keep(
        LookState(
          userId: userId,
          defaults: LookDefaults.fromJson(json),
          themePick: isSamePerson ? state.themePick : null,
          fontPick: isSamePerson ? state.fontPick : null,
          uploads: uploads,
          loaded: state.loaded,
        ),
      );
      unawaited(FontStore.keepOnly(uploads));
    } on DioException {
      // Offline, or a server without these; the copy here stays.
    }
    await _loadFont(state.fontId);
  }

  /// For the list of fonts, which draws each in itself.
  Future<void> loadFonts() async {
    for (final font in state.uploads) {
      await _loadFont(font.id);
      if (!ref.mounted) return;
    }
  }

  Future<void> _loadFont(String id) async {
    if (!ref.mounted || state.fontNamed(id) != null) return;
    for (final font in state.uploads) {
      if (font.id != id) continue;
      final loaded = await FontStore.load(font, dio: ref.read(dioProvider));
      if (!ref.mounted || loaded == null) return;
      state = state.copyWith(loaded: {...state.loaded, id: loaded});
    }
  }

  /// Turns the wallpaper's colors off, as they would hide the pick.
  Future<void> pickTheme(String theme) async {
    await _keep(
      state.copyWith(themePick: LookPick(theme, state.defaults.themeRevision)),
    );
    await useWallpaper(false);
  }

  Future<void> useWallpaper(bool isOn) async {
    await ref.read(materialYouControllerProvider.notifier).setEnabled(isOn);
    await _useIcon();
  }

  Future<void> pickFont(String id) async {
    await _keep(
      state.copyWith(fontPick: LookPick(id, state.defaults.fontRevision)),
    );
    await _loadFont(id);
  }

  /// Null restores the usual color. Answers with the defaults before it, for
  /// [undoTheme], or null when the server couldn't be told.
  Future<LookDefaults?> setDefaultTheme(String? theme) async {
    final before = await _saveDefault({'themeColor': theme});
    if (before != null) await _useIcon();
    return before;
  }

  /// The old revision also brings back what each device had picked itself.
  Future<bool> undoTheme(LookDefaults before) async {
    final isDone = await _patch({
      'themeColor': before.theme,
      'themeRevision': before.themeRevision,
    });
    if (isDone) await _useIcon();
    return isDone;
  }

  Future<LookDefaults?> setDefaultFont(String id) => _saveDefault({'font': id});

  Future<bool> undoFont(LookDefaults before) =>
      _patch({'font': before.font, 'fontRevision': before.fontRevision});

  Future<LookDefaults?> _saveDefault(Map<String, Object?> change) async {
    try {
      final response = await ref.read(dioProvider).get<Object?>(_defaultsPath);
      final json = response.data;
      if (json is! Map) return null;
      final before = LookDefaults.fromJson(json);
      return await _patch(change) ? before : null;
    } on DioException {
      return null;
    }
  }

  Future<bool> _patch(Map<String, Object?> change) async {
    try {
      final response = await ref
          .read(dioProvider)
          .patch<Object?>(_defaultsPath, data: change);
      final json = response.data;
      if (json is! Map) return false;
      if (!ref.mounted) return true;
      await _keep(state.copyWith(defaults: LookDefaults.fromJson(json)));
      await _loadFont(state.fontId);
      return true;
    } on DioException {
      return false;
    }
  }

  /// The files make one font, which this phone then uses.
  Future<(UploadedFont?, FontUploadFailure?)> uploadFont(
    List<({String path, String name})> files,
  ) async {
    try {
      final body = FormData();
      for (final (:path, :name) in files) {
        body.files.add(
          MapEntry('files', await MultipartFile.fromFile(path, filename: name)),
        );
      }
      final response = await ref
          .read(dioProvider)
          .post<Object?>(
            _fontsPath,
            data: body,
            options: Options(receiveTimeout: Duration.zero),
          );
      final font = UploadedFont.fromJson(response.data);
      if (font == null) return (null, FontUploadFailure.failed);
      if (ref.mounted) {
        state = state.copyWith(uploads: [...state.uploads, font]);
        await pickFont(font.id);
      }
      return (font, null);
    } on DioException catch (error) {
      return (
        null,
        error.response?.statusCode == 400
            ? FontUploadFailure.notAFont
            : FontUploadFailure.failed,
      );
    }
  }

  Future<bool> deleteFont(String id) async {
    try {
      await ref.read(dioProvider).delete<void>('$_fontsPath/$id');
    } on DioException {
      return false;
    }
    if (ref.mounted) {
      await _keep(
        state.copyWith(
          uploads: [
            for (final font in state.uploads)
              if (font.id != id) font,
          ],
        ),
      );
      await refresh();
    }
    return true;
  }

  Future<void> _useIcon() => useAppIcon(
    ref.read(materialYouControllerProvider).seed != null
        ? AppIcon.wallpaper
        : state.theme == originalTheme
        ? AppIcon.original
        : AppIcon.blue,
  );

  Future<void> _keep(LookState look) async {
    state = look;
    await ref.read(preferencesRepositoryProvider).setLook(jsonEncode(look));
  }
}

/// The look saved on this phone, with its font ready to draw with.
Future<LookState> loadLook(PreferencesRepository preferences) async {
  final saved = await preferences.getLook();
  if (saved == null) {
    // From before there were defaults: this phone's own font.
    final font = NoteFont.named(await preferences.getNoteFont());
    return LookState(
      fontPick: font == null || font == NoteFont.sans
          ? null
          : LookPick(font.id, 0),
    );
  }
  final LookState look;
  try {
    look = LookState.fromJson(jsonDecode(saved) as Map<Object?, Object?>);
  } on FormatException {
    return const LookState();
  }
  for (final font in look.uploads) {
    if (font.id != look.fontId) continue;
    final loaded = await FontStore.load(font);
    if (loaded != null) return look.copyWith(loaded: {font.id: loaded});
  }
  return look;
}
