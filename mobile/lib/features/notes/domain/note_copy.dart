import 'markdown/delta_to_markdown.dart';
import 'note.dart';
import 'note_attachment.dart';
import 'note_blocks.dart';
import 'note_media.dart';

/// A note as it is on screen, to be sent somewhere else. Mirrors the web's
/// note-copy.ts.
class NoteCopy {
  const NoteCopy({
    required this.title,
    required this.content,
    this.files = const [],
  });

  final String title;
  final String? content;
  final List<NoteAttachment> files;

  /// The files that aren't in the text, which go under it.
  List<NoteAttachment> get filesUnderText {
    final used = mediaIdsIn(content);
    return [
      for (final file in files)
        if (!used.contains(file.id)) file,
    ];
  }
}

const _indent = '    ';

/// Runs with the address of each link after its words, unless the words show
/// it already.
List<InlineRun> withAddresses(List<InlineRun> runs) {
  final out = <InlineRun>[];
  for (var i = 0; i < runs.length; i++) {
    out.add(runs[i]);
    final link = runs[i].link;
    final isLast = i + 1 == runs.length || runs[i + 1].link != link;
    if (link == null || !isLast) continue;
    var first = i;
    while (first > 0 && runs[first - 1].link == link) {
      first--;
    }
    final words = [for (var k = first; k <= i; k++) runs[k].text].join();
    final address = link.replaceFirst(RegExp('^mailto:'), '');
    if (words.trim().isEmpty || words.contains(address)) continue;
    out.add(InlineRun(' ($address)'));
  }
  return out;
}

String _plainLine(NoteBlock block, String? marker) {
  final text = withAddresses(block.runs).map((run) => run.text).join();
  final pad = _indent * block.level;
  return switch (block.type) {
    BlockType.check => '$pad${block.done ? '☑' : '☐'} $text',
    BlockType.bullet => '$pad• $text',
    BlockType.ordered => '$pad$marker $text',
    BlockType.quote => '> $text',
    _ => '$pad$text',
  };
}

String noteToText(NoteCopy note) {
  final blocks = parseNoteBlocks(note.content);
  final markers = orderedMarkers(blocks);
  final body = [
    for (final (i, block) in blocks.indexed) _plainLine(block, markers[i]),
  ].join('\n').replaceFirst(RegExp(r'^\n+'), '').trimRight();
  final under = [
    for (final file in note.filesUnderText) NoteMedia.of(file).label,
  ].join('\n');
  return [
    if (hasTitleText(note.title)) note.title.trim(),
    if (body.isNotEmpty) body,
    if (under.isNotEmpty) under,
  ].join('\n\n');
}

const _maxNameLength = 100;
final _illegal = RegExp(r'[\\/:*?"<>|\x00-\x1f\x7f]');
final _reserved = RegExp(
  r'^(con|prn|aux|nul|com[1-9]|lpt[1-9])$',
  caseSensitive: false,
);

/// A title as a file name that every system takes.
String fileNameOf(String title) {
  final clean = title
      .replaceAll(_illegal, ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceFirst(RegExp(r'^\.+'), '');
  final name = String.fromCharCodes(
    clean.runes.take(_maxNameLength),
  ).replaceFirst(RegExp(r'[. ]+$'), '');
  if (name.isEmpty) return 'Untitled';
  return _reserved.hasMatch(name) ? '$name note' : name;
}

String _linkTarget(String path) => path.replaceAllMapped(
  RegExp(r'[ ()<>#?%\[\]]'),
  (match) {
    final code = match[0]!.codeUnitAt(0).toRadixString(16).toUpperCase();
    return '%${code.padLeft(2, '0')}';
  },
);

typedef MarkdownCopy = ({
  String name,
  String markdown,

  /// The note's files, and where the text looks for them.
  List<({NoteAttachment file, String path})> files,
});

/// Laid out like the server's Markdown export.
MarkdownCopy noteToMarkdown(NoteCopy note) {
  final name = fileNameOf(note.title);
  final taken = <String>{};
  final references = <String, String>{};
  final files = <({NoteAttachment file, String path})>[];
  for (final file in note.files) {
    final original = file.originalFilename;
    final dot = original.lastIndexOf('.');
    final end = dot > 0 ? dot : original.length;
    final stem = fileNameOf(original.substring(0, end));
    final extension = original.substring(end).toLowerCase();
    var filename = '$stem$extension';
    for (var i = 2; !taken.add(filename.toLowerCase()); i++) {
      filename = '$stem ($i)$extension';
    }
    final path = 'attachments/$name/$filename';
    final link = '[$filename](${_linkTarget(path)})';
    references[file.id] = file.isImage ? '!$link' : link;
    files.add((file: file, path: path));
  }
  final body = deltaToMarkdown(
    decodeNoteOps(note.content),
    referenceTo: (media) => references[media.id] ?? media.label,
  );
  final under = [
    for (final file in note.filesUnderText) references[file.id]!,
  ].join('\n');
  final markdown = [
    if (body.isNotEmpty) body,
    if (under.isNotEmpty) under,
  ].join('\n\n');
  return (name: name, markdown: '$markdown\n', files: files);
}

/// What the phone draws the PDF from: a list of lines and pictures.
/// [pictures] has the file of each picture, [highlights] the color of each
/// highlight.
List<Map<String, Object?>> noteToPdfBlocks(
  NoteCopy note, {
  required Map<String, String> pictures,
  required Map<String, int> highlights,
}) {
  final blocks = parseNoteBlocks(note.content);
  final markers = orderedMarkers(blocks);
  Map<String, Object?> mediaBlock(NoteMedia media) {
    final picture = pictures[media.id];
    return picture == null
        ? {
            'type': BlockType.paragraph.name,
            'runs': [
              {'text': media.label},
            ],
          }
        : {
            'type': 'picture',
            'path': picture,
            'level': media.indent,
            'width': switch (media.size) {
              MediaSize.small => 0.33,
              MediaSize.medium => 0.66,
              MediaSize.full => 1.0,
            },
          };
  }

  return [
    for (final (i, block) in blocks.indexed)
      if (block.media case final media?)
        mediaBlock(media)
      else
        {
          'type': block.type.name,
          'level': block.level,
          'done': block.done,
          'marker': markers[i],
          'runs': [
            for (final run in withAddresses(block.runs))
              {
                'text': run.text,
                'bold': run.bold,
                'italic': run.italic,
                'underline': run.underline || run.link != null,
                'strike': run.strike,
                'code': run.code,
                'highlight': highlights[run.highlight],
              },
          ],
        },
    for (final file in note.filesUnderText) mediaBlock(NoteMedia.of(file)),
  ];
}
