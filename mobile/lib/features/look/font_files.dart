import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/theme/note_typography.dart';
import 'font_store.dart';
import 'look.dart';

/// The files of the app's own fonts, by the id of the font, as in the pubspec.
const _bundled = {
  'sans': ['DMSans-Variable.ttf', 'DMSans-VariableItalic.ttf'],
  'serif': [
    'Literata-Regular.ttf',
    'Literata-Italic.ttf',
    'Literata-Bold.ttf',
    'Literata-BoldItalic.ttf',
  ],
  'mono': [
    'JetBrainsMono-Regular.ttf',
    'JetBrainsMono-Italic.ttf',
    'JetBrainsMono-Bold.ttf',
    'JetBrainsMono-BoldItalic.ttf',
  ],
};

/// Where the files of the font in use are, for code outside Flutter. Empty for
/// the phone's own font.
Future<List<String>> fontFilesOf(LookState look) async {
  final id = look.font.id;
  if (id == NoteFont.system.id) return const [];
  for (final font in look.uploads) {
    if (font.id == id) return FontStore.filesOf(font);
  }
  final names = _bundled[id] ?? const [];
  final folder = Directory(
    p.join((await getTemporaryDirectory()).path, 'fonts'),
  );
  await folder.create(recursive: true);
  return [for (final name in names) await _unpacked(name, folder)];
}

Future<String> _unpacked(String name, Directory folder) async {
  final data = await rootBundle.load('assets/fonts/$name');
  final file = File(p.join(folder.path, name));
  await file.writeAsBytes(Uint8List.sublistView(data));
  return file.path;
}
