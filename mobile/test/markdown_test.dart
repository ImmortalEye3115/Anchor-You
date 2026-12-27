import 'dart:convert';

import 'package:anchor/features/notes/domain/markdown/delta_to_markdown.dart';
import 'package:anchor/features/notes/domain/markdown/markdown_to_delta.dart';
import 'package:anchor/features/notes/domain/note_blocks.dart';
import 'package:anchor/features/notes/presentation/editor/markdown_draft.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _op(String text, [Map<String, dynamic>? attributes]) => {
  'insert': text,
  'attributes': ?attributes,
};

String _content(List<Map<String, dynamic>> ops) => jsonEncode({'ops': ops});

void _expectSame(
  List<Map<String, dynamic>> actual,
  List<Map<String, dynamic>> expected,
) => expect(
  isSameContent(_content(actual), _content(expected)),
  isTrue,
  reason: 'got ${jsonEncode(actual)}',
);

const _photo = '![a photo.jpg](/api/notes/n-1/attachments/a-1#small)';

/// The same notes as the server's round-trip fixtures.
final _cases = <(String, List<Map<String, dynamic>>, String)>[
  (
    'headings and blank lines',
    [
      _op('Title'),
      _op('\n', {'header': 1}),
      _op('Intro\n\n\nSection'),
      _op('\n', {'header': 2}),
      _op('Body\n'),
    ],
    '# Title\nIntro\n\n\n## Section\nBody',
  ),
  (
    'inline marks',
    [
      _op('plain '),
      _op('bold', {'bold': true}),
      _op(' '),
      _op('italic', {'italic': true}),
      _op(' '),
      _op('both', {'bold': true, 'italic': true}),
      _op(' '),
      _op('struck', {'strike': true}),
      _op(' '),
      _op('under', {'underline': true}),
      _op(' '),
      _op('site', {'link': 'https://example.com'}),
      _op('\n'),
    ],
    'plain **bold** *italic* ***both*** ~~struck~~ <u>under</u> '
        '[site](https://example.com)',
  ),
  (
    'highlights',
    [
      _op('yellow', {'highlight': 'yellow'}),
      _op(' '),
      _op('green', {'highlight': 'green'}),
      _op(' '),
      _op('a ', {'highlight': 'yellow'}),
      _op('bold', {'highlight': 'yellow', 'bold': true}),
      _op('\n'),
    ],
    '==yellow== <mark data-color="green">green</mark> ==a **bold**==',
  ),
  (
    'nested lists',
    [
      _op('one'),
      _op('\n', {'list': 'bullet'}),
      _op('nested'),
      _op('\n', {'list': 'bullet', 'indent': 1}),
      _op('deep'),
      _op('\n', {'list': 'bullet', 'indent': 2}),
      _op('first'),
      _op('\n', {'list': 'ordered'}),
      _op('second'),
      _op('\n', {'list': 'ordered'}),
      _op('todo'),
      _op('\n', {'list': 'unchecked'}),
      _op('done'),
      _op('\n', {'list': 'checked'}),
    ],
    '- one\n    - nested\n        - deep\n1. first\n2. second\n'
        '- [ ] todo\n- [x] done',
  ),
  (
    'quote and code block',
    [
      _op('Note this'),
      _op('\n', {'blockquote': true}),
      _op('  const x = 1;'),
      _op('\n', {'code-block': true}),
      _op('# not a heading'),
      _op('\n', {'code-block': true}),
      _op('after\n'),
    ],
    '> Note this\n```\n  const x = 1;\n# not a heading\n```\nafter',
  ),
  (
    'text that looks like markdown',
    [
      _op(
        '2 * 3 = 6\n# not a heading\n- not a bullet\n12. not a number\n'
        'snake_case_name\n  - nor this\n[a](b) and &amp; stay\nx==y ~~ z\n',
      ),
    ],
    '2 \\* 3 = 6\n\\# not a heading\n\\- not a bullet\n12\\. not a number\n'
        'snake_case_name\n  \\- nor this\n\\[a](b) and \\&amp; stay\n'
        'x\\=\\=y \\~\\~ z',
  ),
  (
    'what the editor has no format for',
    [
      _op(
        'Run `ls -a *.md` now\n\n---\n\n| a | b |\n|---|---|\n'
        '![cat](cat.png)\n',
      ),
    ],
    'Run `ls -a *.md` now\n\n---\n\n| a | b |\n|---|---|\n![cat](cat.png)',
  ),
  (
    'files in the text, also indented and right under a list',
    [
      _op('item'),
      _op('\n', {'list': 'bullet'}),
      _op(_photo),
      _op('\n', {'indent': 1}),
      _op('$_photo\nend\n'),
    ],
    '- item\n    $_photo\n$_photo\nend',
  ),
  (
    'a bare link',
    [
      _op('see '),
      _op('https://example.com/a', {'link': 'https://example.com/a'}),
      _op(' now\n'),
    ],
    'see https://example.com/a now',
  ),
];

void main() {
  for (final (name, ops, markdown) in _cases) {
    test('$name: to markdown', () => expect(deltaToMarkdown(ops), markdown));
    test('$name: from markdown', () {
      _expectSame(markdownToDelta(markdown), ops);
    });
  }

  test('markdown written by hand', () {
    _expectSame(
      markdownToDelta(
        '***bold italic***, **bold with *italic* inside**\n'
        '- [ ] Bread\n  - [ ] Rye\n- [x] Milk\n\n'
        '1. Mix\n   - Flour\n2. Bake\n\n'
        '#### Four\n5 * 3 * 2, \\*stars\\*\n',
      ),
      [
        _op('bold italic', {'bold': true, 'italic': true}),
        _op(', '),
        _op('bold with ', {'bold': true}),
        _op('italic', {'bold': true, 'italic': true}),
        _op(' inside', {'bold': true}),
        _op('\nBread'),
        _op('\n', {'list': 'unchecked'}),
        _op('Rye'),
        _op('\n', {'list': 'unchecked', 'indent': 1}),
        _op('Milk'),
        _op('\n', {'list': 'checked'}),
        _op('\nMix'),
        _op('\n', {'list': 'ordered'}),
        _op('Flour'),
        _op('\n', {'list': 'bullet', 'indent': 1}),
        _op('Bake'),
        _op('\n', {'list': 'ordered'}),
        _op('\nFour'),
        _op('\n', {'header': 3}),
        _op('5 * 3 * 2, *stars*\n'),
      ],
    );
  });

  test('going back and forth settles', () {
    for (final (_, _, markdown) in _cases) {
      final once = deltaToMarkdown(markdownToDelta(markdown));
      expect(deltaToMarkdown(markdownToDelta(once)), once);
    }
  });

  test('an untouched draft keeps the stored content as it was', () {
    final content = _content([
      _op('trailing space \n\n\n'),
    ]);
    final draft = MarkdownDraft(content);
    addTearDown(draft.dispose);
    expect(draft.content, content);
    draft.controller.text = '# New';
    expect(decodeNoteOps(draft.content), [
      _op('New'),
      _op('\n', {'header': 1}),
    ]);
    expect(draft.plainText, 'New');
  });

  test('a note with a picture in its text stays out of markdown', () {
    expect(
      MarkdownDraft.canEdit('{"ops":[{"insert":{"image":"a.png"}}]}'),
      isFalse,
    );
    expect(MarkdownDraft.canEdit(null), isTrue);
  });
}
