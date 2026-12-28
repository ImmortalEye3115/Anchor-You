import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:anchor/core/theme/note_typography.dart';
import 'package:anchor/features/look/font_files.dart';
import 'package:anchor/features/look/look.dart';
import 'package:anchor/features/notes/data/note_copy_files.dart';
import 'package:anchor/features/notes/domain/note_attachment.dart';
import 'package:anchor/features/notes/domain/note_copy.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

void send(String name, List<int> bytes) {
  final s = base64Encode(bytes);
  for (var i = 0; i < s.length; i += 800) {
    // ignore: avoid_print
    print('PDF64 $name ${s.substring(i, i + 800 > s.length ? s.length : i + 800)}');
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('copies', (tester) async {
    await tester.runAsync(() async {
      final dir = await getApplicationSupportDirectory();
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(const Rect.fromLTWH(0, 0, 900, 600), Paint()..color = const Color(0xFF3B6EA8));
      canvas.drawCircle(const Offset(600, 200), 90, Paint()..color = const Color(0xFFFFFFFF));
      final image = await recorder.endRecording().toImage(900, 600);
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      final file = File('${dir.path}/a.png')..writeAsBytesSync(png);
      Map<String, Object> t(String s, [Map<String, Object>? a]) => {'insert': s, 'attributes': ?a};
      const long = 'A longer paragraph that has to wrap over more than one line, to see that the text keeps its place and goes on to the next page where it should. ';
      final content = jsonEncode({'ops': [
        t('Heading one'), t('\n', {'header': 1}),
        t('Plain, '), t('bold', {'bold': true}), t(', '), t('italic', {'italic': true}), t(', '), t('struck', {'strike': true}), t(', '), t('marked', {'highlight': 'yellow'}), t(', '), t('code', {'code': true}), t(' and '), t('a link', {'link': 'https://example.com'}), t('. 日本語 😀\n'),
        t(long * 2), t('\n\n'),
        t('Milk'), t('\n', {'list': 'checked'}), t('Bread, a long item that wraps to see where its second line starts, which should be under the first word'), t('\n', {'list': 'unchecked'}), t('Wholemeal'), t('\n', {'list': 'checked', 'indent': 1}),
        t('First'), t('\n', {'list': 'ordered'}), t('Inner'), t('\n', {'list': 'ordered', 'indent': 1}), t('Second'), t('\n', {'list': 'ordered'}),
        t('Dot'), t('\n', {'list': 'bullet'}), t('Ring'), t('\n', {'list': 'bullet', 'indent': 1}),
        t('Heading two'), t('\n', {'header': 2}), t('A quote\nof two lines'), t('\n', {'blockquote': true}),
        t('final x = 1;'), t('\n', {'code-block': true}), t('print(x);'), t('\n', {'code-block': true}),
        t('Before\n![a.png](/api/notes/n1/attachments/a)\nAfter\n![a.png](/api/notes/n1/attachments/a#small)\n'),
        t('Heading three'), t('\n', {'header': 3}),
        for (var i = 0; i < 9; i++) ...[t('$i. ${long * 3}'), t('\n')],
      ]});
      final files = [
        const NoteAttachment(id: 'a', noteId: 'n1', type: AttachmentType.image, originalFilename: 'a.png', mimeType: 'image/png', fileSize: 1),
        const NoteAttachment(id: 'm', noteId: 'n1', type: AttachmentType.audio, originalFilename: 'memo.m4a', mimeType: 'audio/mp4', fileSize: 1),
      ];
      final note = NoteCopy(title: 'A note with everything', content: content, files: files);
      final upload = UploadedFont(id: 'up', name: 'Up', files: const [FontFile('f1')]);
      final folder = Directory('${dir.path}/fonts/up')..createSync(recursive: true);
      final up = await rootBundle.load('assets/fonts/Manrope-Variable.ttf');
      File('${folder.path}/f1').writeAsBytesSync(up.buffer.asUint8List(up.offsetInBytes, up.lengthInBytes));
      final looks = {
        for (final id in ['sans', 'serif', 'mono', 'system']) id: LookState(fontPick: LookPick(id, 0)),
        'upload': LookState(
          fontPick: const LookPick('up', 0),
          uploads: [upload],
          loaded: const {'up': NoteFont.uploaded(id: 'up', family: 'Manrope', ascent: 1, descent: 0.3, capHeight: 0.7)},
        ),
      };
      for (final MapEntry(key: id, value: look) in looks.entries) {
        final pdf = await writePdfCopy('Everything', title: note.title, blocks: noteToPdfBlocks(note, pictures: {'a': file.path}, highlights: {'yellow': 0xFFFFE58A}), fonts: await fontFilesOf(look), scale: look.font.editorScale);
        send('pdf_$id', await pdf.readAsBytes());
      }
      final empty = await writePdfCopy('Empty', title: '', blocks: const []);
      send('empty', await empty.readAsBytes());
      final copy = noteToMarkdown(note);
      final zip = await writeZipCopy(copy.name, copy.markdown, {for (final f in copy.files) f.path: file.path});
      send('zip', await zip.readAsBytes());
    });
  });
}
