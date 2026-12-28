// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:anchor/core/theme/app_theme.dart';
import 'package:anchor/features/notes/domain/note.dart';
import 'package:anchor/features/notes/presentation/widgets/card_body.dart';
import 'package:anchor/features/notes/presentation/widgets/note_card.dart';
import 'package:anchor/features/notes/presentation/widgets/note_more_sheet.dart';
import 'package:anchor/features/tags/domain/emoji.dart';
import 'package:anchor/features/tags/domain/tag.dart';
import 'package:anchor/features/tags/presentation/tags_controller.dart';
import 'package:anchor/features/tags/presentation/widgets/emoji_sheet.dart';
import 'package:anchor/features/tags/presentation/widgets/tag_sheets.dart';
import 'package:anchor/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _tags = [
  Tag(id: 't1', name: 'home', color: '#64B5F6'),
  Tag(id: 't2', name: 'plain'),
  Tag(id: 't3', name: 'shopping', emoji: '🛒'),
];

class _Tags extends TagsController {
  @override
  Stream<List<Tag>> build() => Stream.value(_tags);
}

void main() {
  testWidgets('screens', (tester) async {
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final f in manifest) {
      final loader = FontLoader(f['family'] as String);
      for (final a in f['fonts'] as List) {
        loader.addFont(rootBundle.load(a['asset'] as String));
      }
      await loader.load();
    }
    tester.view.physicalSize = const Size(780, 1500);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    const key = ValueKey('shot');
    Future<void> shot(String name) async {
      final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
      final data = (await tester.runAsync(
        () async => (await box.toImage(
          pixelRatio: 1.3,
        )).toByteData(format: ui.ImageByteFormat.png),
      ))!;
      final text = base64Encode(data.buffer.asUint8List());
      for (var i = 0; i < text.length; i += 3000) {
        print(
          'SHOT $name ${text.substring(i, i + 3000 > text.length ? text.length : i + 3000)}',
        );
      }
    }

    const note = Note(
      id: 'n1',
      title: 'Locker code',
      content: 'secret',
      reminder: NoteReminder(remindAt: '2027-01-05T09:00'),
    );
    late BuildContext page;
    Future<void> pump(ThemeData theme) => tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: ProviderScope(
          overrides: [
            tagsControllerProvider.overrideWith(_Tags.new),
            emojiProvider.overrideWith(
              (ref) => parseEmoji(
                File('assets/emoji.json').readAsStringSync(),
              ),
            ),
            tagNoteCountsProvider.overrideWithValue(const {'t1': 2}),
          ],
          child: MaterialApp(
            theme: theme,
            debugShowCheckedModeBanner: false,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  page = context;
                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 12,
                      children: [
                        const SizedBox(height: 20),
                        for (final lock in [CardLock.closed, CardLock.titled])
                          SizedBox(
                            width: 180,
                            child: NoteCard(
                              note: note.copyWith(id: lock.name),
                              tags: _tags,
                              lock: lock,
                            ),
                          ),
                        const NoteCard(
                          note: note,
                          tags: _tags,
                          lock: CardLock.closed,
                          layout: CardLayout.list,
                        ),
                        const SizedBox(
                          width: 180,
                          child: NoteCard(
                            note: Note(id: 'n2', title: 'Open one'),
                            tags: _tags,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await pump(AppTheme.light());
    await tester.pumpAndSettle();
    await shot('a');
    showNoteMoreSheet(
      page,
      isPinned: false,
      isLocked: true,
      showsTitle: true,
      onShowTitle: (_) {},
      isOwner: true,
      isArchived: false,
      canSeeHistory: true,
      shareCount: 0,
    ).ignore();
    await tester.pumpAndSettle();
    await shot('b');
    Navigator.of(page, rootNavigator: true).pop();
    await tester.pumpAndSettle();
    showTagMenu(page, _tags[1]).ignore();
    await tester.pumpAndSettle();
    await shot('c');
    Navigator.of(page, rootNavigator: true).pop();
    await tester.pumpAndSettle();
    showEmojiSheet(page, value: '😃').ignore();
    await tester.pumpAndSettle();
    await shot('d');
    await tester.enterText(find.byType(TextField), 'cat');
    await tester.pumpAndSettle();
    await shot('e');
  });
}
