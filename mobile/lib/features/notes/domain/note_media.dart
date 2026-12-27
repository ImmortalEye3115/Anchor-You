import 'package:flutter/foundation.dart';

import 'note_attachment.dart';
import 'note_blocks.dart';

enum MediaSize { small, medium, full }

/// A picture or audio file in the text. The note stores it as a plain line of
/// Markdown, which any other Anchor app shows as text; the editor turns that
/// line into an embed and back. Mirrors the web's note-media.ts.
@immutable
class NoteMedia {
  const NoteMedia({
    required this.id,
    required this.noteId,
    required this.name,
    this.size = MediaSize.medium,
    this.indent = 0,
  });

  NoteMedia.of(NoteAttachment attachment)
    : this(
        id: attachment.id,
        noteId: attachment.noteId,
        name: attachment.originalFilename,
      );

  static const embedKey = 'media';

  static final _line = RegExp(
    r'^!\[([^\]\n]*)\]\(/api/notes/([\w-]+)/attachments/([\w-]+)'
    r'(?:#(small|full))?\)$',
  );
  static final _unsafe = RegExp(r'[\[\]\\\s]+');
  static final _audio = RegExp(
    r'\.(mp3|wav|m4a|mp4|ogg|opus|aac|webm)$',
    caseSensitive: false,
  );

  static NoteMedia? parse(String line, {int indent = 0}) {
    final match = _line.firstMatch(line);
    if (match == null) return null;
    return NoteMedia(
      id: match[3]!,
      noteId: match[2]!,
      name: match[1]!,
      size: MediaSize.values.asNameMap()[match[4]] ?? MediaSize.medium,
      indent: indent.clamp(0, maxListIndent),
    );
  }

  /// The files in copied text; null when there is anything else in it.
  static List<NoteMedia>? parseAll(String text) {
    final files = <NoteMedia>[];
    for (final line in text.split(RegExp(r'\r?\n'))) {
      if (line.trim().isEmpty) continue;
      final media = parse(line.trim());
      if (media == null) return null;
      files.add(media);
    }
    return files.isEmpty ? null : files;
  }

  final String id;
  final String noteId;
  final String name;
  final MediaSize size;
  final int indent;

  bool get isAudio => _audio.hasMatch(name);

  /// Where the file itself isn't shown.
  String get label => '[${isAudio ? 'Audio' : 'Picture'}: $name]';

  String get line {
    final label = name.replaceAll(_unsafe, ' ').trim();
    final mark = size == MediaSize.medium ? '' : '#${size.name}';
    return '![$label](/api/notes/$noteId/attachments/$id$mark)';
  }

  NoteMedia copyWith({MediaSize? size, int? indent}) => NoteMedia(
    id: id,
    noteId: noteId,
    name: name,
    size: size ?? this.size,
    indent: (indent ?? this.indent).clamp(0, maxListIndent),
  );

  /// What the editor's embed holds: the line, and its indent before it.
  String get embed => '${' ' * indent}$line';

  static NoteMedia? ofEmbed(Object? data) {
    if (data is! String) return null;
    final line = data.trimLeft();
    return parse(line, indent: data.length - line.length);
  }

  /// The file in an editor op's insert; null for text and other embeds.
  static NoteMedia? ofInsert(Object? insert) =>
      insert is Map ? ofEmbed(insert[embedKey]) : null;

  @override
  bool operator ==(Object other) =>
      other is NoteMedia &&
      other.id == id &&
      other.noteId == noteId &&
      other.name == name &&
      other.size == size &&
      other.indent == indent;

  @override
  int get hashCode => Object.hash(id, noteId, name, size, indent);
}

/// The file a stored line stands for; null for any other line.
NoteMedia? mediaOfLine(
  Iterable<(String, Map<String, dynamic>)> runs,
  Map<String, dynamic> attributes,
) {
  if (attributes.keys.any((key) => key != 'indent')) return null;
  if (runs.isEmpty || runs.any((run) => run.$2.isNotEmpty)) return null;
  final indent = attributes['indent'];
  return NoteMedia.parse(
    runs.map((run) => run.$1).join(),
    indent: indent is int ? indent : 0,
  );
}

/// A stored note's ops as the editor shows them, with its files as embeds.
List<dynamic> toEditorOps(List<dynamic> ops) {
  final hasMedia = ops.any(
    (op) =>
        op is Map &&
        op['insert'] is String &&
        (op['insert'] as String).contains('/attachments/'),
  );
  if (!hasMedia) return ops;
  final out = <dynamic>[];
  var line = <Map<String, dynamic>>[];
  for (final op in ops) {
    if (op is! Map) continue;
    final insert = op['insert'];
    final attributes = (op['attributes'] as Map?)?.cast<String, dynamic>();
    if (insert is! String) {
      line.add({'insert': insert, 'attributes': ?attributes});
      continue;
    }
    final parts = insert.split('\n');
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].isNotEmpty) {
        line.add({'insert': parts[i], 'attributes': ?attributes});
      }
      if (i == parts.length - 1) continue;
      final isText = line.every((run) => run['insert'] is String);
      final media = !isText
          ? null
          : mediaOfLine(
              line.map(
                (run) => (
                  run['insert'] as String,
                  run['attributes'] as Map<String, dynamic>? ?? const {},
                ),
              ),
              attributes ?? const {},
            );
      if (media == null) {
        out
          ..addAll(line)
          ..add({'insert': '\n', 'attributes': ?attributes});
      } else {
        out
          ..add({
            'insert': {NoteMedia.embedKey: media.embed},
          })
          ..add({'insert': '\n'});
      }
      line = [];
    }
  }
  return out..addAll(line);
}

/// The editor's ops as they are stored.
List<Map<String, dynamic>> toStoredOps(List<Map<String, dynamic>> ops) {
  if (!ops.any((op) => NoteMedia.ofInsert(op['insert']) != null)) return ops;
  final out = <Map<String, dynamic>>[];
  var isLineStart = true;
  // After a file, whose own line break is already written.
  var skipsBreak = false;
  for (final op in ops) {
    final media = NoteMedia.ofInsert(op['insert']);
    if (media != null) {
      if (!isLineStart) out.add({'insert': '\n'});
      out
        ..add({'insert': media.line})
        ..add({
          'insert': '\n',
          if (media.indent > 0) 'attributes': {'indent': media.indent},
        });
      isLineStart = true;
      skipsBreak = true;
      continue;
    }
    final insert = op['insert'];
    if (insert is! String) {
      out.add(op);
      isLineStart = false;
      skipsBreak = false;
      continue;
    }
    final text = skipsBreak && insert.startsWith('\n')
        ? insert.substring(1)
        : insert;
    skipsBreak = false;
    if (text.isEmpty) continue;
    out.add({...op, 'insert': text});
    isLineStart = text.endsWith('\n');
  }
  return out;
}

Set<String> mediaIdsIn(String? content) {
  if (content == null || !content.contains('/attachments/')) return const {};
  return {
    for (final op in toEditorOps(decodeNoteOps(content)))
      if (op is Map) ?NoteMedia.ofInsert(op['insert'])?.id,
  };
}
