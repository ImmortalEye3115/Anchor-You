import 'dart:convert';

import 'package:anchor/features/notes/domain/note_attachment.dart';
import 'package:anchor/features/notes/domain/note_blocks.dart';
import 'package:anchor/features/notes/domain/note_copy.dart';
import 'package:flutter_test/flutter_test.dart';

NoteAttachment _file(String id, String name) => NoteAttachment(
  id: id,
  noteId: 'n1',
  type: name.toLowerCase().endsWith('.jpg')
      ? AttachmentType.image
      : AttachmentType.audio,
  originalFilename: name,
  mimeType: 'x/y',
  fileSize: 1,
);

String _line(String id, String name) =>
    '![$name](/api/notes/n1/attachments/$id#small)';

String _stored(List<Object> ops) => jsonEncode({'ops': ops});

List<Object> _item(String text, String list, [int indent = 0]) => [
  {'insert': text},
  {
    'insert': '\n',
    'attributes': {'list': list, if (indent > 0) 'indent': indent},
  },
];

void main() {
  test('text keeps lists, numbers and indents readable', () {
    final content = _stored([
      ..._item('Milk', 'checked'),
      ..._item('Eggs', 'unchecked'),
      {'insert': 'Then\n'},
      ..._item('First', 'ordered'),
      ..._item('Inner', 'ordered', 1),
      ..._item('Dot', 'bullet', 2),
      ..._item('Second', 'ordered'),
      {'insert': 'Said'},
      {
        'insert': '\n',
        'attributes': {'blockquote': true},
      },
    ]);
    expect(
      noteToText(NoteCopy(title: ' Shop ', content: content)),
      [
        'Shop',
        '',
        '☑ Milk',
        '☐ Eggs',
        'Then',
        '1. First',
        '    a. Inner',
        '        • Dot',
        '2. Second',
        '> Said',
      ].join('\n'),
    );
  });

  test('text has the address of a link after its words, once', () {
    const link = 'https://example.com/a';
    final content = _stored([
      {'insert': 'See '},
      {
        'insert': 'the ',
        'attributes': {'link': link},
      },
      {
        'insert': 'site',
        'attributes': {'link': link, 'bold': true},
      },
      {'insert': ' or '},
      {
        'insert': link,
        'attributes': {'link': link},
      },
      {'insert': '\n'},
    ]);
    expect(
      noteToText(NoteCopy(title: '', content: content)),
      'See the site ($link) or $link',
    );
  });

  final files = [_file('a', 'My photo.JPG'), _file('c', 'memo.m4a')];
  final withPicture = _stored([
    {
      'insert': 'Bold',
      'attributes': {'bold': true},
    },
    {'insert': '\n${_line('a', 'My photo.JPG')}\nAfter\n'},
  ]);

  test('text names files where they are, and the others under the text', () {
    expect(
      noteToText(NoteCopy(title: '', content: withPicture, files: files)),
      'Bold\n[Picture: My photo.JPG]\nAfter\n\n[Audio: memo.m4a]',
    );
  });

  test('Markdown points at the files that go along', () {
    final copy = noteToMarkdown(
      NoteCopy(title: 'a/b: Trip', content: withPicture, files: files),
    );
    expect(copy.name, 'a b Trip');
    expect(copy.files.map((entry) => entry.path), [
      'attachments/a b Trip/My photo.jpg',
      'attachments/a b Trip/memo.m4a',
    ]);
    const at = 'attachments/a%20b%20Trip';
    expect(
      copy.markdown,
      '**Bold**\n![My photo.jpg]($at/My%20photo.jpg)\nAfter\n\n'
      '[memo.m4a]($at/memo.m4a)\n',
    );
  });

  test('the PDF gets each picture where it is, and names the audio', () {
    final blocks = noteToPdfBlocks(
      NoteCopy(title: '', content: withPicture, files: files),
      pictures: {'a': '/files/a.jpg'},
      highlights: const {},
    );
    expect(blocks.map((block) => block['type']), [
      BlockType.paragraph.name,
      'picture',
      BlockType.paragraph.name,
      BlockType.paragraph.name,
    ]);
    expect(blocks[1], containsPair('path', '/files/a.jpg'));
    expect(blocks[1], containsPair('width', 0.33));
    expect(blocks.last['runs'], [
      {'text': '[Audio: memo.m4a]'},
    ]);
  });

  test('titles become names that every system takes', () {
    expect(fileNameOf(''), 'Untitled');
    expect(fileNameOf('CON'), 'CON note');
    expect(fileNameOf('what? *now*'), 'what now');
    expect(fileNameOf('..hidden. '), 'hidden');
  });

  test('a checklist is seen in a stored note', () {
    expect(hasChecklist(_stored(_item('Milk', 'unchecked'))), isTrue);
    expect(hasChecklist(_stored(_item('Milk', 'bullet'))), isFalse);
    expect(hasChecklist(null), isFalse);
  });
}
