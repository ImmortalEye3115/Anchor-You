import 'dart:convert';

import 'package:anchor/core/theme/app_theme.dart';
import 'package:anchor/features/notes/domain/note_blocks.dart';
import 'package:anchor/features/notes/domain/note_media.dart';
import 'package:anchor/features/notes/presentation/editor/editor_palette.dart';
import 'package:anchor/features/notes/presentation/editor/line_kind.dart';
import 'package:anchor/features/notes/presentation/editor/rich_text_editor.dart';
import 'package:anchor/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';

const _media = NoteMedia(id: 'a-1', noteId: 'n-1', name: 'photo.jpg');
const _line = '![photo.jpg](/api/notes/n-1/attachments/a-1)';

String _content(List<Map<String, dynamic>> ops) => jsonEncode({'ops': ops});

String _textOf(String content) => [
  for (final op in decodeNoteOps(content)) (op as Map)['insert'],
].join();

void main() {
  group('files in the text', () {
    test('are plain lines of Markdown, as in the browser', () {
      expect(_media.line, _line);
      expect(NoteMedia.parse(_line), _media);
      final full = _media.copyWith(size: MediaSize.full);
      expect(full.line, endsWith('/a-1#full)'));
      expect(NoteMedia.parse(full.line), full);
      expect(NoteMedia.parse('![cat](https://a.test/cat.png)'), isNull);
      expect(NoteMedia.parse('see $_line'), isNull);
    });

    test('become embeds in the editor and lines again when saved', () {
      final ops = [
        {'insert': 'Hello\n$_line'},
        {
          'insert': '\n',
          'attributes': {'indent': 2},
        },
        {'insert': 'Bye\n'},
      ];
      final shown = toEditorOps(ops).cast<Map<String, dynamic>>();
      expect(
        shown.map((op) => op['insert']).toList(),
        [
          'Hello',
          '\n',
          {'media': '  $_line'},
          '\n',
          'Bye',
          '\n',
        ],
      );
      final stored = toStoredOps(shown);
      expect(
        Document.fromJson(stored).toDelta(),
        Document.fromJson(ops).toDelta(),
      );
    });

    test('get a line of their own even beside text', () {
      final stored = toStoredOps([
        {'insert': 'a'},
        {
          'insert': {'media': _line},
        },
        {'insert': 'b\n'},
      ]);
      expect(stored.map((op) => op['insert']).join(), 'a\n$_line\nb\n');
    });

    test('stay text in a list or with formatting', () {
      for (final ops in [
        [
          {'insert': _line},
          {
            'insert': '\n',
            'attributes': {'list': 'bullet'},
          },
        ],
        [
          {
            'insert': _line,
            'attributes': {'bold': true},
          },
          {'insert': '\n'},
        ],
      ]) {
        expect(
          toEditorOps(ops).every((op) => (op as Map)['insert'] is String),
          isTrue,
        );
      }
    });

    test('are named in versions, and left out of previews', () {
      final content = _content([
        {'insert': 'a\n$_line\n'},
      ]);
      expect(parseNoteBlocks(content)[1].text, '[Picture: photo.jpg]');
      expect(snippetTextOf(content), 'a');
      expect(plainTextOf(content), 'a\nphoto.jpg');
      expect(mediaIdsIn(content), {'a-1'});
    });
  });

  group('the editor', () {
    Future<RichTextEditorState> pump(
      WidgetTester tester,
      List<Map<String, dynamic>> ops, {
      void Function(MediaInText item)? onItem,
    }) async {
      final key = GlobalKey<RichTextEditorState>();
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: const [
            ...AppLocalizations.localizationsDelegates,
            FlutterQuillLocalizations.delegate,
          ],
          home: Scaffold(
            body: SingleChildScrollView(
              controller: scroll,
              child: RichTextEditor(
                key: key,
                initialContent: _content(ops),
                focusNode: focus,
                scrollController: scroll,
                palette: EditorPalette(
                  muted: Colors.grey,
                  surface: Colors.white,
                  border: Colors.grey,
                  background: Colors.white,
                  highlightFill: (_) => Colors.yellow,
                  highlightInk: (_) => Colors.orange,
                ),
                mediaBuilder: (context, item) {
                  onItem?.call(item);
                  return SizedBox(height: 80, child: Text(item.media.name));
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return key.currentState!;
    }

    testWidgets('puts a file under the line of the caret', (tester) async {
      final editor = await pump(tester, [
        {'insert': 'One\nTwo\n'},
      ]);
      editor.controller.updateSelection(
        const TextSelection.collapsed(offset: 2),
        ChangeSource.local,
      );
      editor.applyLineKind(LineKind.text);
      await tester.pump();
      editor.controller.updateSelection(
        const TextSelection.collapsed(offset: 2),
        ChangeSource.local,
      );
      editor.insertMedia(_media);
      await tester.pumpAndSettle();
      expect(_textOf(editor.getContent()), startsWith('One\n$_line\nTwo\n'));
      expect(find.text('photo.jpg'), findsOneWidget);
      expect(editor.selection.baseOffset, 6);
    });

    testWidgets('puts a file at the end of a text nobody touched, with a line '
        'under it', (tester) async {
      final editor = await pump(tester, [
        {'insert': 'milk'},
        {
          'insert': '\n',
          'attributes': {'list': 'unchecked'},
        },
      ]);
      editor.insertMedia(_media);
      await tester.pumpAndSettle();
      expect(_textOf(editor.getContent()), 'milk\n$_line\n\n');
      expect(editor.checklistCount.items, 1);
    });

    testWidgets('keeps typing off a file’s line', (tester) async {
      final editor = await pump(tester, [
        {'insert': '$_line\nend\n'},
      ]);
      editor.controller.replaceText(
        1,
        0,
        'x',
        const TextSelection.collapsed(offset: 2),
      );
      await tester.pumpAndSettle();
      expect(_textOf(editor.getContent()), '$_line\nx\nend\n');
      expect(editor.selection.baseOffset, 3);
      editor.controller.replaceText(
        0,
        0,
        'y',
        const TextSelection.collapsed(offset: 1),
      );
      await tester.pumpAndSettle();
      expect(_textOf(editor.getContent()), 'y\n$_line\nx\nend\n');
    });

    testWidgets('Backspace under a file picks it and keeps the text', (
      tester,
    ) async {
      MediaInText? item;
      final editor = await pump(tester, [
        {'insert': '$_line\nend\n'},
      ], onItem: (shown) => item = shown);
      editor.controller.updateSelection(
        const TextSelection.collapsed(offset: 2),
        ChangeSource.local,
      );
      editor.controller.replaceText(
        1,
        1,
        '',
        const TextSelection.collapsed(offset: 1),
      );
      await tester.pumpAndSettle();
      expect(_textOf(editor.getContent()), '$_line\nend\n');
      expect(item!.isPicked, isTrue);

      item!.onChange(size: MediaSize.small);
      await tester.pumpAndSettle();
      item!.onChange(indent: 1);
      await tester.pumpAndSettle();
      expect(item!.isPicked, isTrue);
      expect(item!.media.size, MediaSize.small);
      expect(item!.media.indent, 1);
      expect(
        decodeNoteOps(editor.getContent()).any(
          (op) => (op as Map)['attributes']?['indent'] == 1,
        ),
        isTrue,
      );

      item!.onRemove();
      await tester.pumpAndSettle();
      expect(_textOf(editor.getContent()), 'end\n');
    });

    testWidgets('a deleted file leaves the text everywhere, and Undo puts it '
        'back', (tester) async {
      final editor = await pump(tester, [
        {'insert': 'a\n$_line\nb\n$_line\n'},
      ]);
      final before = _textOf(editor.getContent());
      final edit = editor.removeMedia('a-1')!;
      await tester.pumpAndSettle();
      expect(_textOf(editor.getContent()), 'a\nb\n\n');
      expect(edit.undo(), isTrue);
      await tester.pumpAndSettle();
      expect(_textOf(editor.getContent()), before);
      expect(editor.removeMedia('other'), isNull);
    });
  });

  test('copied text is files only when every line is one', () {
    const line = '![a.jpg](/api/notes/n-1/attachments/a-1#small)';
    expect(NoteMedia.parseAll('$line\n\n$line\n'), hasLength(2));
    expect(NoteMedia.parseAll(line)!.single.size, MediaSize.small);
    expect(NoteMedia.parseAll('$line\nmore'), isNull);
    expect(NoteMedia.parseAll(''), isNull);
  });
}
