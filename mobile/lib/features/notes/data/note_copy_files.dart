import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

const _channel = MethodChannel('anchor/note_copy');

/// Where the files made for the share menu live. The copies from before go:
/// the apps that got them have read them.
Future<Directory> _emptyFolder() async {
  final folder = Directory(
    path.join((await getTemporaryDirectory()).path, 'copies'),
  );
  if (folder.existsSync()) await folder.delete(recursive: true);
  return folder.create(recursive: true);
}

Future<File> writeTextCopy(String name, String text) async =>
    File(path.join((await _emptyFolder()).path, name)).writeAsString(text);

/// A zip of [name].md and the files it points at, which are read from the
/// paths in [files] by their place in the zip.
Future<File> writeZipCopy(
  String name,
  String markdown,
  Map<String, String> files,
) async {
  final file = File(path.join((await _emptyFolder()).path, '$name.zip'));
  await _channel.invokeMethod<void>('zip', {
    'path': file.path,
    'textName': '$name.md',
    'text': markdown,
    'files': files,
  });
  return file;
}

/// Set in the font of the files in [fonts]; in the phone's own without any.
Future<File> writePdfCopy(
  String name, {
  required String title,
  required List<Map<String, Object?>> blocks,
  List<String> fonts = const [],
  double scale = 1,
}) async {
  final file = File(path.join((await _emptyFolder()).path, '$name.pdf'));
  await _channel.invokeMethod<void>('pdf', {
    'path': file.path,
    'title': title,
    'blocks': blocks,
    'fonts': fonts,
    'scale': scale,
  });
  return file;
}
