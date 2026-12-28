import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/logging/app_logger.dart';
import '../../core/logging/log_tags.dart';
import '../../core/theme/note_typography.dart';
import 'font_metrics.dart';
import 'look.dart';

/// Uploaded fonts, kept on this phone so they work without the server.
abstract final class FontStore {
  /// The engine keeps a font until the app closes.
  static final Map<String, NoteFont> _loaded = {};

  static Future<Directory> _folderOf(String fontId) async =>
      Directory(p.join((await _root()).path, fontId));

  static Future<Directory> _root() async => Directory(
    p.join((await getApplicationSupportDirectory()).path, 'fonts'),
  );

  /// The files of [font] that are on this phone.
  static Future<List<String>> filesOf(UploadedFont font) async {
    final folder = await _folderOf(font.id);
    return [
      for (final file in font.files)
        if (File(p.join(folder.path, file.id)) case final saved
            when saved.existsSync())
          saved.path,
    ];
  }

  /// Null when the font isn't here and [dio] can't fetch it either.
  static Future<NoteFont?> load(UploadedFont font, {Dio? dio}) async {
    if (_loaded[font.id] case final loaded?) return loaded;
    try {
      final folder = await _folderOf(font.id);
      final contents = <Uint8List>[];
      for (final file in font.files) {
        final saved = File(p.join(folder.path, file.id));
        if (!saved.existsSync()) {
          if (dio == null) return null;
          await folder.create(recursive: true);
          final part = File('${saved.path}.part');
          final response = await dio.get<List<int>>(
            '/api/fonts/${font.id}/files/${file.id}',
            options: Options(
              responseType: ResponseType.bytes,
              receiveTimeout: Duration.zero,
            ),
          );
          await part.writeAsBytes(response.data ?? const [], flush: true);
          await part.rename(saved.path);
        }
        contents.add(await saved.readAsBytes());
      }
      final metrics = readFontMetrics(contents.first);
      if (metrics == null) return null;
      final family = 'anchor-${font.id}';
      final loader = FontLoader(family);
      for (final bytes in contents) {
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await loader.load();
      return _loaded[font.id] = NoteFont.uploaded(
        id: font.id,
        family: family,
        ascent: metrics.ascent,
        descent: metrics.descent,
        capHeight: metrics.capHeight,
      );
    } on DioException {
      return null;
    } catch (error, stack) {
      AppLogger.instance.error(
        LogTags.app,
        'Font could not be loaded',
        error: error,
        stackTrace: stack,
      );
      return null;
    }
  }

  /// Deletes the fonts that aren't in [fonts] any more.
  static Future<void> keepOnly(List<UploadedFont> fonts) async {
    try {
      final root = await _root();
      if (!root.existsSync()) return;
      final ids = {for (final font in fonts) font.id};
      await for (final folder in root.list()) {
        if (!ids.contains(p.basename(folder.path))) {
          await folder.delete(recursive: true);
        }
      }
    } on FileSystemException {
      // They only take space.
    }
  }
}
