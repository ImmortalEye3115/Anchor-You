// ignore_for_file: avoid_print, directives_ordering
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:anchor/core/network/server_config_provider.dart';
import 'package:anchor/core/theme/app_theme.dart';
import 'package:anchor/features/notes/domain/note.dart';
import 'package:anchor/features/notes/presentation/widgets/card_body.dart';
import 'package:anchor/features/notes/presentation/widgets/note_card.dart';
import 'package:anchor/features/tags/domain/tag.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _home = Tag(id: 't1', name: 'Home', color: '#2B7FFF');
const _shop = Tag(id: 't2', name: 'Shopping', emoji: '🛒');
const _due = NoteReminder(
  remindAt: '2027-01-01T18:00',
  recurrence: ReminderRecurrence.weekly,
);
final _long = [
  'Flights land at 9 on Friday.', 'Tram 28 early.', 'Pastries at the corner.',
  'Book the castle.', 'Ask Ana about fado.', 'Pack light, hills are steep.',
  'Museum closed on Monday.', 'Leave a day for Sintra.', 'Check the ferries.',
  'Take a jacket.', 'Buy tickets.', 'More.', 'More.', 'More.',
].join('\n');

NoteCard _card(
  String title,
  CardLock lock, {
  String? content = 'One line of words.',
  String? background,
  List<Tag> tags = const [],
  NoteReminder? reminder,
}) => NoteCard(
  note: Note(
    id: '$title$lock${tags.length}$background$reminder',
    title: title,
    content: content,
    background: background,
    reminder: reminder,
  ),
  tags: tags,
  lock: lock,
  layout: CardLayout.masonry,
);

void main() {
  testWidgets('cards', (tester) async {
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final f in manifest) {
      final loader = FontLoader(f['family'] as String);
      for (final a in f['fonts'] as List) {
        loader.addFont(rootBundle.load(a['asset'] as String));
      }
      await loader.load();
    }
    tester.view.physicalSize = const Size(1500, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    const key = ValueKey('shot');
    const locked = CardLock.closed;
    const none = CardLock.none;
    for (final (name, theme) in [
      ('a', AppTheme.light()),
      ('b', AppTheme.dark()),
    ]) {
      Widget column(List<Widget> cards) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: cards,
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            serverUrlProvider.overrideWithValue('https://example.test'),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: theme,
            home: RepaintBoundary(
              key: key,
              child: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 12,
                    children: [
                      column([
                        _card('Normal', none),
                        _card('Normal', none, tags: const [_home]),
                        _card('Normal', none, reminder: _due),
                        _card('Normal', none, tags: const [_home, _shop], reminder: _due),
                        _card('Locked', locked, background: 'pattern_music'),
                      ]),
                      column([
                        _card('Locked', locked),
                        _card('Locked', locked, tags: const [_home]),
                        _card('Locked', locked, reminder: _due),
                        _card('Locked', locked, tags: const [_home, _shop], reminder: _due),
                        _card('', locked, background: 'color_yellow'),
                      ]),
                      column([
                        _card('Gift ideas', locked, background: 'pattern_travel', tags: const [_home]),
                        _card('A longer title of a locked note that takes two lines', locked, background: 'pattern_waves', tags: const [_home, _shop]),
                        _card('', locked, background: 'pattern_groceries', reminder: _due),
                        _card('Lines', locked, background: 'pattern_grid', tags: const [_home]),
                      ]),
                      column([
                        _card('Lisbon trip', none, content: _long, tags: const [_home, _shop]),
                        _card('Moving house', none, content: _long, background: 'color_yellow', tags: const [_home], reminder: _due),
                      ]),
                      column([
                        _card('No tags', none, content: _long),
                        _card('Pattern', none, content: _long, background: 'pattern_travel', tags: const [_home]),
                      ]),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
      final data = (await tester.runAsync(
        () async => (await box.toImage(
          pixelRatio: 2,
        )).toByteData(format: ui.ImageByteFormat.png),
      ))!;
      final text = base64Encode(data.buffer.asUint8List());
      for (var i = 0; i < text.length; i += 3000) {
        print(
          'SHOT $name ${text.substring(i, i + 3000 > text.length ? text.length : i + 3000)}',
        );
      }
    }
  });
}
