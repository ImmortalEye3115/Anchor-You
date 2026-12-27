import 'package:dart_quill_delta/dart_quill_delta.dart';

import '../../domain/note_media.dart';
import 'document_lines.dart';
import 'editor_format.dart';
import 'line_kind.dart';

Map<String, Object> _embedOf(NoteMedia media) => {
  NoteMedia.embedKey: media.embed,
};

Delta _from(int offset) => Delta()..retain(offset);

/// Puts a file on a line of its own: before the line when [offset] is at its
/// start, else under it. The caret goes on the line after it.
({Delta change, int caret}) buildInsertMediaDelta(
  List<ParsedLine> lines,
  int offset,
  NoteMedia media,
) {
  bool isCode(int index) =>
      lineKindOf(lines[index].newlineAttributes) == LineKind.code;
  var index = lineIndexAt(lines, offset);
  if (index < 0) index = lines.length - 1;
  final start = lines[index].startOffset;
  var isAfter = offset > start;
  // A code block stays in one piece.
  if (isCode(index)) {
    if (index > 0 && isCode(index - 1)) isAfter = true;
    while (isAfter && index + 1 < lines.length && isCode(index + 1)) {
      index++;
    }
  }
  if (!isAfter) {
    return (
      change: _from(start)
        ..insert(_embedOf(media))
        ..insert('\n'),
      caret: start + 2,
    );
  }
  final line = lines[index];
  final end = line.startOffset + line.length;
  if (index < lines.length - 1) {
    return (
      change: _from(end)
        ..insert(_embedOf(media))
        ..insert('\n'),
      caret: end + 2,
    );
  }
  // The last line's break moves down, to a plain line under the file.
  final attributes = line.newlineAttributes;
  final change = _from(end - 1)
    ..insert('\n', attributes)
    ..insert(_embedOf(media))
    ..insert('\n');
  if (attributes != null && attributes.isNotEmpty) {
    change.retain(1, {for (final key in attributes.keys) key: null});
  }
  return (change: change, caret: end + 2);
}

Delta buildChangeMediaDelta(ParsedLine line, {MediaSize? size, int? indent}) =>
    _from(line.startOffset)
      ..insert(_embedOf(line.media!.copyWith(size: size, indent: indent)))
      ..delete(1);

/// Null when no line passes [test].
Delta? buildRemoveMediaDelta(
  List<ParsedLine> lines,
  bool Function(ParsedLine line) test,
) {
  final change = Delta();
  var cursor = 0;
  for (final line in lines) {
    if (line.media == null || !test(line)) continue;
    if (line.startOffset > cursor) change.retain(line.startOffset - cursor);
    // The note always keeps its last line break.
    final isLast = line == lines.last;
    change.delete(isLast ? line.length - 1 : line.length);
    cursor = line.startOffset + line.length;
  }
  return change.isEmpty ? null : change;
}
