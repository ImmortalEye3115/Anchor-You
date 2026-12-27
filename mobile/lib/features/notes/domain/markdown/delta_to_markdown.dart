import 'dart:math' as math;

import '../note_blocks.dart';
import '../note_media.dart';

/// Quill ops as Markdown. Mirrors the server's delta-to-markdown.ts, but keeps
/// code spans, rules, images and bare links as typed, so a note can go to
/// Markdown and back without losing text.
///
/// [referenceTo] gives what to write for a file in the text instead of its
/// stored line.
String deltaToMarkdown(
  List<dynamic> ops, {
  String Function(NoteMedia media)? referenceTo,
}) {
  final lines = _linesOf(ops);
  final out = <String>[];
  final counters = <int, int>{};
  var i = 0;
  while (i < lines.length) {
    if (lines[i].isCode) {
      final block = <String>[];
      while (i < lines.length && lines[i].isCode) {
        block.add(lines[i].text);
        i++;
      }
      final fence = '`' * math.max(3, _longestBacktickRun(block) + 1);
      out.addAll([fence, ...block, fence]);
      counters.clear();
      continue;
    }
    final line = lines[i++];
    if (mediaOfLine(line.runs, line.attributes) case final media?) {
      counters.clear();
      final text = referenceTo?.call(media) ?? line.text;
      out.add('${_indentUnit * line.indent}$text');
      continue;
    }
    final prefix = _prefixOf(line, counters);
    final text = _renderInline(line.runs);
    final isRule =
        prefix.isEmpty &&
        _rule.hasMatch(text) &&
        (out.isEmpty || out.last.isEmpty);
    out.add('$prefix${isRule ? text : _escapeStart(text)}'.trimRight());
  }
  return out.join('\n').trimRight();
}

/// Whether Markdown can hold everything in these ops.
bool canBeMarkdown(List<dynamic> ops) =>
    ops.every((op) => op is Map && op['insert'] is String);

const _indentUnit = '    ';
const _highlightNames = {
  'yellow',
  'green',
  'blue',
  'pink',
  'purple',
  'red',
};

final _rule = RegExp(r'^-{3,}$');
final _alphanumeric = RegExp(r'[\p{L}\p{N}]', unicode: true);
final _tagStart = RegExp('[A-Za-z/]');
final _entity = RegExp(r'&(?:#\d{1,7}|#[xX][0-9a-fA-F]{1,6}|[a-zA-Z]{2,31});');
final _linkStart = RegExp(r'\[[^\]]*\]\(');
final _backticks = RegExp('`+');
final _plainUrl = RegExp(r'^https?://[^\s<>()*_`~=\\]*[A-Za-z0-9/]$');

/// Line starts a Markdown reader would take as a block marker.
final _blockStart = RegExp(
  r'^(?:#{1,6}(?:\s|$)|[-+](?:\s|$)|\d{1,9}[.)](?:\s|$)|>|-{2,}\s*$|=+\s*$|'
  r'\[[ xX]\](?:\s|$)|```|~~~)',
);

class _Line {
  const _Line(this.runs, this.attributes);

  final List<(String, Map<String, dynamic>)> runs;
  final Map<String, dynamic> attributes;

  String get text => runs.map((run) => run.$1).join();

  bool get isCode =>
      attributes['code-block'] != null && attributes['code-block'] != false;

  int get indent {
    final indent = attributes['indent'];
    return indent is int ? indent.clamp(0, maxListIndent) : 0;
  }
}

List<_Line> _linesOf(List<dynamic> ops) {
  final lines = <_Line>[];
  var runs = <(String, Map<String, dynamic>)>[];
  for (final op in ops) {
    if (op is! Map || op['insert'] is! String) continue;
    final attributes =
        (op['attributes'] as Map?)?.cast<String, dynamic>() ??
        const <String, dynamic>{};
    final parts = (op['insert'] as String).split('\n');
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].isNotEmpty) runs.add((parts[i], attributes));
      if (i < parts.length - 1) {
        lines.add(_Line(runs, attributes));
        runs = [];
      }
    }
  }
  if (runs.isNotEmpty) lines.add(_Line(runs, const {}));
  return lines;
}

int _longestBacktickRun(List<String> lines) {
  var longest = 0;
  for (final line in lines) {
    for (final match in _backticks.allMatches(line)) {
      longest = math.max(longest, match.end - match.start);
    }
  }
  return longest;
}

String _prefixOf(_Line line, Map<int, int> counters) {
  final list = line.attributes['list'];
  if (list == null) {
    counters.clear();
  } else {
    // A shallower item ends the deeper runs.
    counters.removeWhere((level, _) => level > line.indent);
  }
  final header = line.attributes['header'];
  if (header is int && header >= 1) return '${'#' * math.min(header, 3)} ';
  final pad = _indentUnit * line.indent;
  switch (list) {
    case 'bullet':
      return '$pad- ';
    case 'ordered':
      final count = (counters[line.indent] ?? 0) + 1;
      counters[line.indent] = count;
      return '$pad$count. ';
    case 'checked':
      return '$pad- [x] ';
    case 'unchecked':
      return '$pad- [ ] ';
  }
  return line.attributes['blockquote'] == true ? '> ' : '';
}

String _escapeStart(String line) {
  final text = line.trimLeft();
  if (!_blockStart.hasMatch(text)) return line;
  final space = line.substring(0, line.length - text.length);
  // "\1." isn't an escape; the dot has to carry it.
  final digits = RegExp(r'^\d*').firstMatch(text)![0]!;
  return '$space$digits\\${text.substring(digits.length)}';
}

class _Marks {
  _Marks(Map<String, dynamic> attributes)
    : bold = attributes['bold'] == true,
      italic = attributes['italic'] == true,
      underline = attributes['underline'] == true,
      strike = attributes['strike'] == true,
      highlight = switch (attributes['highlight']) {
        null || false => null,
        final String name when _highlightNames.contains(name) => name,
        _ => 'yellow',
      },
      link = attributes['link'] is String
          ? attributes['link'] as String
          : null;

  final bool bold;
  final bool italic;
  final bool underline;
  final bool strike;
  final String? highlight;
  final String? link;

  bool isSameAs(_Marks other) =>
      bold == other.bold &&
      italic == other.italic &&
      underline == other.underline &&
      strike == other.strike &&
      highlight == other.highlight &&
      link == other.link;
}

String _renderInline(List<(String, Map<String, dynamic>)> source) {
  final runs = <(String, _Marks)>[];
  for (final (text, attributes) in source) {
    final marks = _Marks(attributes);
    if (runs.isNotEmpty && runs.last.$2.isSameAs(marks)) {
      runs.last = (runs.last.$1 + text, marks);
    } else {
      runs.add((text, marks));
    }
  }
  final out = StringBuffer();
  for (var i = 0; i < runs.length;) {
    final highlight = runs[i].$2.highlight;
    final inner = StringBuffer();
    for (; i < runs.length && runs[i].$2.highlight == highlight; i++) {
      final next = i + 1 < runs.length ? runs[i + 1].$1 : '';
      inner.write(_applyMarks(runs[i].$1, runs[i].$2, next));
    }
    out.write(
      switch (highlight) {
        null => '$inner',
        'yellow' => _wrapCore('$inner', (core) => '==$core=='),
        _ => _wrapCore(
          '$inner',
          (core) => '<mark data-color="$highlight">$core</mark>',
        ),
      },
    );
  }
  return '$out';
}

/// Markdown delimiters must hug the words.
String _wrapCore(String text, String Function(String core) wrap) {
  final core = text.trim();
  if (core.isEmpty) return text;
  final start = text.indexOf(core);
  return text.substring(0, start) +
      wrap(core) +
      text.substring(start + core.length);
}

String _applyMarks(String text, _Marks marks, String next) =>
    _wrapCore(text, (core) {
      final link = marks.link;
      final isBare =
          link == core &&
          marks.highlight == null &&
          _plainUrl.hasMatch(core) &&
          (next.isEmpty || next.startsWith(' ') || text.endsWith(' '));
      var out = isBare ? core : _escapeInline(core);
      if (marks.italic) out = '*$out*';
      if (marks.bold) out = '**$out**';
      if (marks.underline) out = '<u>$out</u>';
      if (marks.strike) out = '~~$out~~';
      if (link == null || isBare) return out;
      final target = RegExp(r'[\s()]').hasMatch(link)
          ? '<${link.replaceAll(RegExp('[<>]'), '')}>'
          : link;
      return '[$out]($target)';
    });

/// Escapes what a Markdown reader would take as formatting.
String _escapeInline(String text) {
  final out = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    final char = text[i];
    final next = i + 1 < text.length ? text[i + 1] : '';
    if (char == '`') {
      // A code span is kept as typed, with its backticks.
      final run = _backticks.matchAsPrefix(text, i)![0]!;
      final close = text.indexOf(run, i + run.length);
      if (close != -1) {
        out.write(text.substring(i, close + run.length));
        i = close + run.length - 1;
      } else {
        out.write('\\`' * run.length);
        i += run.length - 1;
      }
    } else if (char == '\\' || char == '*') {
      out.write('\\$char');
    } else if (char == '~' && next == '~') {
      out.write(r'\~\~');
      i++;
    } else if (char == '=' &&
        (i == 0 || next.isEmpty || next == '=' || text[i - 1] == '=')) {
      out.write(r'\=');
    } else if (char == '<' && _tagStart.hasMatch(next)) {
      out.write(r'\<');
    } else if (char == '&' && _entity.matchAsPrefix(text, i) != null) {
      out.write(r'\&');
    } else if (char == '[' &&
        (i == 0 || text[i - 1] != '!') &&
        _linkStart.matchAsPrefix(text, i) != null) {
      out.write(r'\[');
    } else if (char == '_') {
      final isInsideWord =
          i > 0 &&
          _alphanumeric.hasMatch(text[i - 1]) &&
          _alphanumeric.hasMatch(next);
      out.write(isInsideWord ? '_' : r'\_');
    } else {
      out.write(char);
    }
  }
  return '$out';
}
