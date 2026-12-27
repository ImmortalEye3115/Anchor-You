import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:anchor/core/network/connectivity_provider.dart';
import 'package:anchor/core/theme/app_theme.dart';
import 'package:anchor/features/notes/data/repository/note_attachments_repository.dart';
import 'package:anchor/features/notes/data/waveform.dart';
import 'package:anchor/features/notes/domain/note_attachment.dart';
import 'package:anchor/features/notes/domain/note_media.dart';
import 'package:anchor/features/notes/presentation/editor/editor_palette.dart';
import 'package:anchor/features/notes/presentation/editor/inline_media.dart';
import 'package:anchor/features/notes/presentation/editor/rich_text_editor.dart';
import 'package:anchor/features/notes/presentation/widgets/add_sheet.dart';
import 'package:anchor/features/notes/presentation/widgets/audio_stage.dart';
import 'package:anchor/features/notes/presentation/widgets/note_attachments_strip.dart';
import 'package:anchor/features/notes/presentation/widgets/note_surface.dart';
import 'package:anchor/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Repository extends Mock implements NoteAttachmentsRepository {}

Future<void> shot(WidgetTester tester, String name) async {
  final box = tester.allRenderObjects.whereType<RenderRepaintBoundary>().first;
  final data = (await tester.runAsync(
    () async => (await box.toImage(
      pixelRatio: 1.4,
    )).toByteData(format: ui.ImageByteFormat.png),
  ))!;
  final text = base64Encode(data.buffer.asUint8List());
  for (var i = 0; i < text.length; i += 3000) {
    final end = i + 3000 > text.length ? text.length : i + 3000;
    // ignore: avoid_print
    print('SHOT $name ${text.substring(i, end)}');
  }
}

void main() {
  late Directory folder;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    // The add sheet makes a recorder and a player as soon as it opens.
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final (name, answer) in [
      ('com.llfbandit.record/messages', null),
      ('com.ryanheise.just_audio.methods', <String, Object?>{}),
    ]) {
      final channel = MethodChannel(name);
      messenger.setMockMethodCallHandler(channel, (_) async => answer);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }
    folder = Directory.systemTemp.createTempSync('inline-media');
    addTearDown(() => folder.deleteSync(recursive: true));
  });

  Future<String> picture(String name, Color color, Size size) async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(size.width, size.height),
          [color, Colors.black],
        ),
    );
    final image = await recorder.endRecording().toImage(
      size.width.toInt(),
      size.height.toInt(),
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('${folder.path}/$name');
    file.writeAsBytesSync(bytes!.buffer.asUint8List());
    return file.path;
  }

  testWidgets('pictures are drawn in the text and in the strip, with their '
      'buttons on a tap', (tester) async {
    for (final font in jsonDecode(
          await rootBundle.loadString('FontManifest.json'),
        )
        as List<dynamic>) {
      final loader = FontLoader((font as Map)['family'] as String);
      for (final asset in font['fonts'] as List<dynamic>) {
        loader.addFont(rootBundle.load((asset as Map)['asset'] as String));
      }
      await loader.load();
    }
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final paths = (await tester.runAsync(
      () async => [
        await picture('a.png', Colors.red, const Size(600, 400)),
        await picture('b.png', Colors.blue, const Size(300, 400)),
      ],
    ))!;
    final attachments = [
      for (final (i, path) in paths.indexed)
        NoteAttachment(
          id: 'a-$i',
          noteId: 'n-1',
          type: AttachmentType.image,
          originalFilename: 'photo $i.png',
          mimeType: 'image/png',
          fileSize: 1,
          localPath: path,
        ),
    ];
    final repository = _Repository();
    when(
      () => repository.watchAttachments('n-1'),
    ).thenAnswer((_) => Stream.value(attachments));
    when(
      () => repository.currentIdOf(any()),
    ).thenAnswer((call) => call.positionalArguments.first as String);

    final editor = GlobalKey<RichTextEditorState>();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final opened = <String>[];
    String line(int i) => NoteMedia.of(attachments[i]).line;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isOnlineProvider.overrideWithValue(true),
          noteAttachmentsRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          localizationsDelegates: const [
            ...AppLocalizations.localizationsDelegates,
            FlutterQuillLocalizations.delegate,
          ],
          home: Builder(
            builder: (context) {
              final appearance = NoteAppearance.of(context, null);
              return Scaffold(
                body: SingleChildScrollView(
                  controller: scroll,
                  child: Column(
                    children: [
                      TextButton(
                        onPressed: () => showAddSheet(
                          context,
                          existing: attachments,
                          appearance: appearance,
                          onExisting: (file) => editor.currentState!
                              .insertMedia(NoteMedia.of(file)),
                        ),
                        child: const Text('Add here'),
                      ),
                      NoteAttachmentsStrip(
                        noteId: 'n-1',
                        appearance: appearance,
                        canEdit: true,
                        isOwner: true,
                        onAdd: () {},
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: RichTextEditor(
                          key: editor,
                          initialContent: jsonEncode({
                            'ops': [
                              {
                                'insert':
                                    'First line\n${line(0)}\n'
                                    '${line(1).replaceFirst(')', '#small)')}\n'
                                    '${line(0).replaceFirst('a-0', 'gone')}\n'
                                    'Last line\n',
                              },
                            ],
                          }),
                          focusNode: focus,
                          scrollController: scroll,
                          palette: EditorPalette(
                            muted: appearance.colors.muted,
                            surface: appearance.colors.surface,
                            border: appearance.colors.border,
                            background: appearance.colors.bg,
                            highlightFill: (_) => Colors.yellow,
                            highlightInk: (_) => Colors.orange,
                          ),
                          mediaBuilder: (context, item) => InlineMedia(
                            noteId: 'n-1',
                            item: item,
                            appearance: appearance,
                            onOpen: (file) => opened.add(file.id),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    Future<void> settle() async {
      for (var i = 0; i < 30; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await settle();
    expect(find.text('Media · 2'), findsOneWidget);
    expect(find.byType(InlineMedia), findsNWidgets(3));
    expect(find.text('photo 0.png isn’t in this note any more'), findsOne);
    final wide = tester.getSize(
      find.descendant(
        of: find.byType(InlineMedia).first,
        matching: find.byType(Image),
      ),
    );
    expect(wide.width, closeTo((390 - 32) * 0.78, 1));
    expect(wide.height, closeTo(wide.width * 2 / 3, 1));

    await tester.tap(
      find.descendant(
        of: find.byType(InlineMedia).at(1),
        matching: find.byType(Image),
      ),
    );
    await settle();
    expect(opened, isEmpty);
    expect(find.bySemanticsLabel('Take out of the text'), findsOneWidget);
    await shot(tester, 'a');
    await tester.tap(find.bySemanticsLabel('Full width'));
    await settle();
    expect(editor.currentState!.getContent(), contains('a-1#full'));
    expect(focus.hasFocus, isFalse, reason: 'no keyboard for a button');

    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.tap(find.bySemanticsLabel('Cut'));
    await settle();
    expect(copied, line(1).replaceFirst(')', '#full)'));
    expect(editor.currentState!.getContent(), isNot(contains('a-1')));

    await tester.tap(find.text('Media · 2'));
    await settle();
    await tester.tap(find.text('Add here'));
    await settle();
    await tester.tap(find.bySemanticsLabel('photo 1.png, open').last);
    await settle();
    expect(find.byType(InlineMedia, skipOffstage: false), findsNWidgets(3));
  });

  testWidgets('the player shows the waveform and its length', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          waveformProvider.overrideWith(
            (ref, file) async => [
              for (var i = 0; i < 400; i++)
                0.15 + 0.8 * math.sin(i / 23).abs() * math.sin(i * 1.7).abs(),
            ],
          ),
        ],
        child: RepaintBoundary(
          key: const ValueKey('stage'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.dark(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: const Material(
              color: Colors.black,
              child: AudioStage(name: 'Memo.m4a', file: '/memo.m4a'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final painter = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<WaveformPainter>()
        .single;
    expect(painter.peaks, hasLength(400));
    expect(find.text('0:00'), findsNWidgets(2));
    await shot(tester, 'b');
  });

  testWidgets('a note without files has a button that adds the first', (
    tester,
  ) async {
    final repository = _Repository();
    when(
      () => repository.watchAttachments('n-1'),
    ).thenAnswer((_) => Stream.value(const []));
    var taps = 0;
    Future<void> pump({required bool canEdit}) async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            noteAttachmentsRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Builder(
              builder: (context) => Scaffold(
                body: NoteAttachmentsStrip(
                  noteId: 'n-1',
                  appearance: NoteAppearance.of(context, null),
                  canEdit: canEdit,
                  isOwner: true,
                  onAdd: () => taps++,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pump(canEdit: true);
    await tester.tap(find.text('Add media'));
    await tester.pumpAndSettle();
    expect(taps, 1);

    await pump(canEdit: false);
    expect(find.text('Add media'), findsNothing);
  });
}
