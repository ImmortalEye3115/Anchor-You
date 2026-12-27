import 'dart:math' as math;

import '../note_blocks.dart';
import '../note_media.dart';

typedef _Attributes = Map<String, dynamic>;
typedef _Op = Map<String, dynamic>;

/// Markdown as Quill ops. Mirrors the web's markdown-mapping.ts, but anything
/// outside the editor's formats (code spans, rules, images, wiki links) stays
/// in the text as typed.
List<Map<String, dynamic>> markdownToDelta(String markdown) {
  final lines = markdown.split(RegExp(r'\r\n|\r|\n'));
  if (lines.isNotEmpty && lines.last.isEmpty) lines.removeLast();

  final out = <_ParsedLine>[];
  final levels = <_ListLevel>[];
  _Fence? fence;
  var blanks = 0;
  var isAfterParagraph = false;

  void flushBlanks() {
    for (; blanks > 0; blanks--) {
      out.add(_ParsedLine([], {}));
    }
  }

  for (final raw in lines) {
    if (fence case final open?) {
      final closing = _fence.firstMatch(raw);
      if (closing != null &&
          closing[1]![0] == open.char &&
          closing[1]!.length >= open.length &&
          closing[2]!.trim().isEmpty) {
        fence = null;
        continue;
      }
      final indent = math.min(
        open.indent,
        raw.length - raw.trimLeft().length,
      );
      out.add(
        _ParsedLine(
          [
            {'insert': raw.substring(indent)},
          ],
          {'code-block': true},
        ),
      );
      continue;
    }

    final opening = _fence.firstMatch(raw);
    if (opening != null &&
        !(opening[1]![0] == '`' && opening[2]!.contains('`'))) {
      flushBlanks();
      fence = _Fence(
        opening[1]![0],
        opening[1]!.length,
        raw.length - raw.trimLeft().length,
      );
      levels.clear();
      isAfterParagraph = false;
      continue;
    }

    if (raw.trim().isEmpty) {
      blanks++;
      isAfterParagraph = false;
      continue;
    }

    final width = _widthOf(_leadingSpace.firstMatch(raw)![0]!);
    final file = NoteMedia.parse(raw.trim());
    if (file != null) {
      flushBlanks();
      levels.clear();
      final indent = math.min(width ~/ 4, maxListIndent);
      out.add(
        _ParsedLine(
          [
            {'insert': raw.trim()},
          ],
          {if (indent > 0) 'indent': indent},
        ),
      );
      isAfterParagraph = false;
      continue;
    }

    final item = _listItem.firstMatch(raw);

    if (levels.isNotEmpty &&
        blanks == 0 &&
        item == null &&
        width >= levels.last.contentColumn) {
      // List items are single lines, so a wrapped line joins the item.
      final wrapped = out.last.ops;
      if (wrapped.isNotEmpty) _pushText(wrapped, ' ', const {});
      wrapped.addAll(_parseInline(raw.trim()));
      continue;
    }

    final quote = _quote.firstMatch(raw);
    if (quote != null) {
      flushBlanks();
      levels.clear();
      out.add(
        _ParsedLine(_parseInline(raw.substring(quote.end)), {
          'blockquote': true,
        }),
      );
      isAfterParagraph = false;
      continue;
    }

    final heading = _heading.firstMatch(raw);
    if (heading != null) {
      flushBlanks();
      levels.clear();
      out.add(
        _ParsedLine(_parseInline(heading[2] ?? ''), {
          'header': math.min(heading[1]!.length, 3),
        }),
      );
      isAfterParagraph = false;
      continue;
    }

    final underline = _underline.firstMatch(raw);
    if (isAfterParagraph && underline != null) {
      out.last.attributes['header'] = underline[1]![0] == '=' ? 1 : 2;
      isAfterParagraph = false;
      continue;
    }

    if (item != null && !_rule.hasMatch(raw)) {
      final marker = item[2]!;
      final spacing = item[3]!.length;
      final task = _task.firstMatch(item[4]!);
      final level = _levelOf(levels, width, out.isEmpty ? null : out.last);
      flushBlanks();
      levels
        ..length = level
        ..add(
          _ListLevel(
            width,
            width +
                marker.length +
                (spacing == 0 || spacing > 4 ? 1 : spacing),
          ),
        );
      out.add(
        _ParsedLine(_parseInline(task == null ? item[4]! : task[2]!), {
          'list': task != null
              ? (task[1] == ' ' ? 'unchecked' : 'checked')
              : marker.length > 1
              ? 'ordered'
              : 'bullet',
          if (level > 0) 'indent': level,
        }),
      );
      isAfterParagraph = false;
      continue;
    }

    flushBlanks();
    levels.clear();
    out.add(_ParsedLine(_parseInline(raw.trimRight()), {}));
    isAfterParagraph = !_rule.hasMatch(raw);
  }

  final ops = <_Op>[];
  for (final line in out) {
    ops
      ..addAll(line.ops)
      ..add({
        'insert': '\n',
        if (line.attributes.isNotEmpty) 'attributes': line.attributes,
      });
  }
  if (ops.isEmpty) ops.add({'insert': '\n'});
  return ops;
}

final _fence = RegExp(r'^ {0,3}(`{3,}|~{3,})(.*)$');
final _heading = RegExp(r'^ {0,3}(#{1,6})(?:[ \t]+(.*?))?[ \t]*#*[ \t]*$');
final _underline = RegExp(r'^ {0,3}(=+|-+)[ \t]*$');
final _rule = RegExp(
  r'^ {0,3}(?:(?:\*[ \t]*){3,}|(?:-[ \t]*){3,}|(?:_[ \t]*){3,})$',
);
final _quote = RegExp(r'^ {0,3}(?:>[ \t]?)+');
final _listItem = RegExp(r'^([ \t]*)([-*+]|\d{1,9}[.)])([ \t]+|$)(.*)$');
final _task = RegExp(r'^\[([ xX])\](?:[ \t]+|$)(.*)$');
final _leadingSpace = RegExp(r'^[ \t]*');

class _ParsedLine {
  _ParsedLine(this.ops, this.attributes);

  final List<_Op> ops;
  final _Attributes attributes;
}

class _Fence {
  const _Fence(this.char, this.length, this.indent);

  final String char;
  final int length;
  final int indent;
}

class _ListLevel {
  const _ListLevel(this.column, this.contentColumn);

  final int column;
  final int contentColumn;
}

int _widthOf(String space) {
  var width = 0;
  for (var i = 0; i < space.length; i++) {
    width += space[i] == '\t' ? 4 - width % 4 : 1;
  }
  return width;
}

/// At most one deeper than the item above, as the editor allows.
int _levelOf(List<_ListLevel> levels, int width, _ParsedLine? previous) {
  while (levels.isNotEmpty && width < levels.last.column) {
    levels.removeLast();
  }
  var level = levels.length;
  if (levels.isNotEmpty && width < levels.last.column + 2) level--;
  final previousLevel = previous?.attributes['list'] == null
      ? -1
      : (previous!.attributes['indent'] as int? ?? 0);
  return math.max(
    0,
    math.min(level, math.min(previousLevel + 1, maxListIndent)),
  );
}

// ---------------------------------------------------------------------------
// Inline
// ---------------------------------------------------------------------------

const _entities = {
  'amp': '&',
  'lt': '<',
  'gt': '>',
  'quot': '"',
  'apos': "'",
  'nbsp': '\u00a0',
};
const _highlightNames = {
  'yellow',
  'green',
  'blue',
  'pink',
  'purple',
  'red',
};

final _punctuation = RegExp(r'[!-/:-@\[-`{-~]');
final _alphanumeric = RegExp(r'[\p{L}\p{N}]', unicode: true);
final _backticks = RegExp('`+');
final _markOpen = RegExp(r'<mark(\s[^>]*)?>', caseSensitive: false);
final _markColor = RegExp(
  r'''\bdata-color\s*=\s*["']?([\w-]+)''',
  caseSensitive: false,
);
final _autolink = RegExp(r'<((?:https?|mailto):[^>\s]+)>');
final _bareUrl = RegExp(r'https?://[^\s<]+');
final _entity = RegExp(
  r'&(#\d{1,7}|#[xX][0-9a-fA-F]{1,6}|[a-zA-Z]{2,31});',
);

List<_Op> _parseInline(String text) {
  final ops = <_Op>[];
  _scan(text, const {}, ops);
  return ops;
}

void _pushText(List<_Op> ops, String text, _Attributes marks) {
  if (text.isEmpty) return;
  ops.add({
    'insert': text,
    if (marks.isNotEmpty) 'attributes': {...marks},
  });
}

void _scan(String text, _Attributes marks, List<_Op> ops) {
  final buffer = StringBuffer();
  void flush() {
    _pushText(ops, '$buffer', marks);
    buffer.clear();
  }

  var i = 0;
  while (i < text.length) {
    final char = text[i];
    final next = i + 1 < text.length ? text[i + 1] : '';

    if (char == '\\' && next.isNotEmpty && _punctuation.hasMatch(next)) {
      buffer.write(next);
      i += 2;
      continue;
    }

    if (char == '`') {
      final run = _backticks.matchAsPrefix(text, i)![0]!;
      final close = text.indexOf(run, i + run.length);
      final end = close == -1 ? i + run.length : close + run.length;
      buffer.write(text.substring(i, end));
      i = end;
      continue;
    }

    if (char == '<') {
      if (text.toLowerCase().startsWith('<u>', i)) {
        final close = _indexOfClose(text, '</u>', i + 3);
        if (close != -1) {
          flush();
          _scan(
            text.substring(i + 3, close),
            {...marks, 'underline': true},
            ops,
          );
          i = close + 4;
          continue;
        }
      }
      final mark = _markOpen.matchAsPrefix(text, i);
      if (mark != null) {
        final close = _indexOfClose(text, '</mark>', mark.end);
        if (close != -1) {
          final name = _markColor
              .firstMatch(mark[1] ?? '')?[1]
              ?.toLowerCase();
          flush();
          _scan(text.substring(mark.end, close), {
            ...marks,
            'highlight': _highlightNames.contains(name) ? name : 'yellow',
          }, ops);
          i = close + '</mark>'.length;
          continue;
        }
      }
      final autolink = _autolink.matchAsPrefix(text, i);
      if (autolink != null) {
        flush();
        _pushText(ops, autolink[1]!, {...marks, 'link': autolink[1]});
        i = autolink.end;
        continue;
      }
    }

    if (char == '!' && next == '[') {
      final image = _matchLink(text, i + 1);
      if (image != null) {
        buffer.write(text.substring(i, image.end));
        i = image.end;
        continue;
      }
    }

    if (char == '[') {
      final link = _matchLink(text, i);
      if (link != null && link.target.isNotEmpty) {
        flush();
        _scan(link.label, {...marks, 'link': link.target}, ops);
        i = link.end;
        continue;
      }
    }

    if (char == '=' && next == '=') {
      final close = _endOfHighlight(text, i + 2);
      if (close != null) {
        flush();
        _scan(
          text.substring(i + 2, close),
          {...marks, 'highlight': 'yellow'},
          ops,
        );
        i = close + 2;
        continue;
      }
    }

    if (char == '*' || char == '_' || char == '~') {
      final emphasis = _matchEmphasis(text, i);
      if (emphasis != null) {
        flush();
        _scan(emphasis.inner, {...marks, ...emphasis.marks}, ops);
        i += emphasis.length;
        continue;
      }
    }

    if (char == 'h' && !marks.containsKey('link')) {
      final bare = _bareUrl.matchAsPrefix(text, i);
      if (bare != null) {
        var url = bare[0]!.replaceFirst(RegExp(r'[.,;:!?*_~=]+$'), '');
        if (url.endsWith(')') && !url.contains('(')) {
          url = url.substring(0, url.length - 1);
        }
        final address = url.replaceAllMapped(
          RegExp(r'\\([!-/:-@\[-`{-~])'),
          (match) => match[1]!,
        );
        flush();
        _pushText(ops, address, {...marks, 'link': address});
        i += url.length;
        continue;
      }
    }

    if (char == '&') {
      final entity = _entity.matchAsPrefix(text, i);
      if (entity != null) {
        buffer.write(_decodeEntity(entity[1]!));
        i = entity.end;
        continue;
      }
    }

    buffer.write(char);
    i++;
  }
  flush();
}

String _decodeEntity(String body) {
  if (!body.startsWith('#')) return _entities[body] ?? '&$body;';
  final isHex = body.startsWith('#x') || body.startsWith('#X');
  final code = int.tryParse(
    body.substring(isHex ? 2 : 1),
    radix: isHex ? 16 : 10,
  );
  return code == null || code <= 0 || code > 0x10FFFF
      ? '&$body;'
      : String.fromCharCode(code);
}

int _indexOfClose(String text, String close, int from) {
  final lower = text.toLowerCase();
  for (var i = from; i < text.length; i++) {
    if (text[i] == '\\') {
      i++;
    } else if (lower.startsWith(close, i)) {
      return i;
    }
  }
  return -1;
}

({String label, String target, int end})? _matchLink(String text, int start) {
  final labelEnd = _closing(text, start, '[', ']');
  if (labelEnd == null ||
      labelEnd + 1 >= text.length ||
      text[labelEnd + 1] != '(') {
    return null;
  }
  final targetEnd = _closing(text, labelEnd + 1, '(', ')');
  if (targetEnd == null) return null;
  var target = text
      .substring(labelEnd + 2, targetEnd)
      .trim()
      .replaceFirst(RegExp(r'''\s+["'(].*$'''), '')
      .trim();
  if (target.length > 1 && target.startsWith('<') && target.endsWith('>')) {
    target = target.substring(1, target.length - 1);
  }
  return (
    label: text.substring(start + 1, labelEnd),
    target: target.replaceAllMapped(RegExp(r'\\(.)'), (match) => match[1]!),
    end: targetEnd + 1,
  );
}

int? _closing(String text, int start, String open, String close) {
  var depth = 0;
  for (var i = start; i < text.length; i++) {
    final char = text[i];
    if (char == '\\') {
      i++;
    } else if (char == open) {
      depth++;
    } else if (char == close && --depth == 0) {
      return i;
    }
  }
  return null;
}

/// Where the closing "==" starts; it can't sit in a code span or a link.
int? _endOfHighlight(String text, int first) {
  if (first >= text.length || text[first].trim().isEmpty) return null;
  for (var i = first; i < text.length; i++) {
    final char = text[i];
    if (char == '\\') {
      i++;
    } else if (char == '`') {
      final run = _backticks.matchAsPrefix(text, i)![0]!;
      final close = text.indexOf(run, i + run.length);
      i = (close == -1 ? i : close) + run.length - 1;
    } else if (char == '[') {
      final link = _matchLink(text, i);
      if (link != null) i = link.end - 1;
    } else if (i > first &&
        text.startsWith('==', i) &&
        text[i - 1].trim().isNotEmpty) {
      return i;
    }
  }
  return null;
}

final _strike = RegExp(r'~~(?!\s)(.+?)(?<!\s)~~');
final _starRuns = _emphasisRuns(r'\*');
final _lineRuns = _emphasisRuns('_');

List<(RegExp, _Attributes)> _emphasisRuns(String mark) => [
  (
    RegExp('$mark{3}(?!\\s)(.+?)(?<!\\s)$mark{3}'),
    const {'bold': true, 'italic': true},
  ),
  (RegExp('$mark{2}(?!\\s)(.+?)(?<!\\s)$mark{2}'), const {'bold': true}),
  (
    RegExp(
      '$mark(?!\\s)((?:$mark{2}.*?$mark{2}|\\\\.|[^$mark])+?)(?<!\\s)$mark',
    ),
    const {'italic': true},
  ),
];

({String inner, int length, _Attributes marks})? _matchEmphasis(
  String text,
  int start,
) {
  final char = text[start];
  if (char == '~') {
    final match = _strike.matchAsPrefix(text, start);
    if (match == null) return null;
    return (
      inner: match[1]!,
      length: match.end - start,
      marks: const {'strike': true},
    );
  }
  // Underscores inside words stay as typed.
  if (char == '_' && start > 0 && _alphanumeric.hasMatch(text[start - 1])) {
    return null;
  }
  for (final (pattern, marks) in char == '*' ? _starRuns : _lineRuns) {
    final match = pattern.matchAsPrefix(text, start);
    if (match == null) continue;
    var inner = match[1]!;
    var end = match.end;
    // In "**bold *and italic***" the extra mark closes the inner run.
    if (marks.length == 1 && marks.containsKey('bold')) {
      while (end < text.length && text[end] == char) {
        inner += char;
        end++;
      }
    }
    if (char == '_' &&
        end < text.length &&
        _alphanumeric.hasMatch(text[end])) {
      continue;
    }
    return (inner: inner, length: end - start, marks: marks);
  }
  return null;
}
