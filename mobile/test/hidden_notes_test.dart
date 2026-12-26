import 'package:anchor/core/theme/app_theme.dart';
import 'package:anchor/features/hidden_notes/hidden_note_gate.dart';
import 'package:anchor/features/hidden_notes/hidden_notes.dart';
import 'package:anchor/features/hidden_notes/screen_lock.dart';
import 'package:anchor/features/notes/data/repository/notes_repository.dart';
import 'package:anchor/features/notes/domain/note.dart';
import 'package:anchor/features/notes/presentation/notes_controller.dart';
import 'package:anchor/features/notes/presentation/widgets/note_card.dart';
import 'package:anchor/features/tags/data/repository/tags_repository.dart';
import 'package:anchor/features/tags/domain/tag.dart';
import 'package:anchor/features/tags/presentation/tags_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mocktail/mocktail.dart';

class _MockNotes extends Mock implements NotesRepository {}

class _MockTags extends Mock implements TagsRepository {}

class _FakeLock implements ScreenLock {
  _FakeLock({this.answer = true});

  bool answer;
  int asked = 0;
  final List<bool> private = [];

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<bool> confirm(String title) async {
    asked++;
    return answer;
  }

  @override
  Future<void> setPrivate(bool isPrivate) async => private.add(isPrivate);
}

const _hiddenTag = Tag(id: 'h', name: hiddenTagName);
const _secret = Note(
  id: 'n1',
  title: 'Birthday surprise',
  content: 'A trip to Lisbon',
  tagIds: ['h'],
);

void main() {
  setUpAll(() => registerFallbackValue(_hiddenTag));

  group('the hidden tag', () {
    test('is never listed with the other tags', () async {
      final tags = _MockTags();
      when(tags.watchTags).thenAnswer(
        (_) => Stream.value(const [_hiddenTag, Tag(id: 't', name: 'trips')]),
      );
      final container = ProviderContainer(
        overrides: [tagsRepositoryProvider.overrideWithValue(tags)],
      );
      addTearDown(container.dispose);
      container
        ..listen(tagsControllerProvider, (_, _) {})
        ..listen(hiddenTagIdsProvider, (_, _) {});
      final shown = await container.read(tagsControllerProvider.future);
      expect(shown.map((tag) => tag.name), ['trips']);
      expect(await container.read(hiddenTagIdsProvider.future), {'h'});
    });

    test('is made once, then used again', () async {
      final tags = _MockTags();
      final notes = _MockNotes();
      var stored = <Tag>[];
      when(tags.getTags).thenAnswer((_) async => stored);
      when(() => tags.createTag(any())).thenAnswer((call) async {
        final tag = call.positionalArguments.single as Tag;
        stored = [tag];
        return tag;
      });
      when(() => notes.addTags(any(), any())).thenAnswer((_) async {});
      when(() => notes.removeTags(any(), any())).thenAnswer((_) async {});
      final container = ProviderContainer(
        overrides: [
          tagsRepositoryProvider.overrideWithValue(tags),
          notesRepositoryProvider.overrideWithValue(notes),
        ],
      );
      addTearDown(container.dispose);
      final hidden = container.read(hiddenNotesProvider);
      await hidden.setHidden(['n1'], true);
      await hidden.setHidden(['n2'], true);
      await hidden.setHidden(['n1'], false);
      verify(() => tags.createTag(any())).called(1);
      final id = stored.single.id;
      verify(() => notes.addTags(['n1'], [id])).called(1);
      verify(() => notes.addTags(['n2'], [id])).called(1);
      verify(() => notes.removeTags(['n1'], [id])).called(1);
    });
  });

  test('widgets leave hidden notes out, notifications keep only the '
      'reminder', () async {
    final container = ProviderContainer(
      overrides: [
        hiddenTagIdsProvider.overrideWith((ref) => Stream.value({'h'})),
        allActiveNotesProvider.overrideWith(
          (ref) => Stream.value(const [_secret, Note(id: 'n2', title: 'Open')]),
        ),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(openActiveNotesProvider, (_, _) {})
      ..listen(discreetActiveNotesProvider, (_, _) {});
    await container.read(hiddenTagIdsProvider.future);
    await container.read(allActiveNotesProvider.future);
    await Future<void>.delayed(Duration.zero);
    final open = container.read(openActiveNotesProvider).value!;
    expect(open.map((note) => note.id), ['n2']);
    final discreet = container.read(discreetActiveNotesProvider).value!;
    expect(discreet.map((note) => note.title), ['Hidden note', 'Open']);
    expect(discreet.first.content, isNull);
  });

  testWidgets('a hidden card draws none of the note', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: Center(
              child: SizedBox(
                width: 160,
                child: NoteCard(note: _secret, tags: [], isHidden: true),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.textContaining('Birthday'), findsNothing);
    expect(find.textContaining('Lisbon'), findsNothing);
    expect(find.byIcon(LucideIcons.lock), findsOneWidget);
    expect(find.bySemanticsLabel('Hidden note'), findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  group('opening a hidden note', () {
    late ProviderContainer container;

    Future<void> pumpGate(
      WidgetTester tester,
      _FakeLock lock, {
      Note note = _secret,
    }) async {
      container = ProviderContainer(
        overrides: [
          screenLockProvider.overrideWithValue(lock),
          hiddenTagIdsProvider.overrideWith((ref) => Stream.value({'h'})),
          noteProvider('n1').overrideWith((ref) => Stream.value(note)),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const HiddenNoteGate(
              noteId: 'n1',
              isMainPage: true,
              child: Text('the words', textDirection: TextDirection.ltr),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pumpAndSettle();
    }

    testWidgets('takes the phone\'s lock', (tester) async {
      final lock = _FakeLock();
      await pumpGate(tester, lock);
      expect(lock.asked, 1);
      expect(lock.private, [true]);
      expect(find.text('the words'), findsOneWidget);
      container.read(unlockedNotesProvider.notifier).lock('n1');
    });

    testWidgets('shows nothing when that fails, and can be tried again', (
      tester,
    ) async {
      final lock = _FakeLock(answer: false);
      await pumpGate(tester, lock);
      expect(find.text('the words', skipOffstage: false), findsNothing);
      expect(find.text('Hidden note'), findsOneWidget);

      lock.answer = true;
      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();
      expect(lock.asked, 2);
      expect(find.text('the words'), findsOneWidget);
      container.read(unlockedNotesProvider.notifier).lock('n1');
    });

    testWidgets('stays unlocked for ten minutes after it is left', (
      tester,
    ) async {
      final lock = _FakeLock();
      await pumpGate(tester, lock);
      final unlocked = container.read(unlockedNotesProvider.notifier);
      var now = DateTime(2026, 12, 26, 12);
      unlocked.clock = () => now;

      // Reading or writing for long doesn't lock it.
      now = now.add(const Duration(minutes: 30));
      await tester.pump(const Duration(minutes: 30));
      expect(find.text('the words'), findsOneWidget);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const SizedBox.shrink(),
        ),
      );
      await tester.pump();
      expect(lock.private, [true, false]);
      expect(container.read(unlockedNotesProvider), {'n1'});

      now = now.add(const Duration(minutes: 9));
      await tester.pump(const Duration(minutes: 9));
      expect(container.read(unlockedNotesProvider), {'n1'});

      now = now.add(const Duration(minutes: 1));
      await tester.pump(const Duration(minutes: 1));
      expect(container.read(unlockedNotesProvider), isEmpty);
    });

    testWidgets('locks while it is open once the app was away for ten '
        'minutes', (tester) async {
      final lock = _FakeLock();
      await pumpGate(tester, lock);
      final unlocked = container.read(unlockedNotesProvider.notifier);
      var now = DateTime(2026, 12, 26, 12);
      unlocked.clock = () => now;

      Future<void> goAwayFor(Duration away) async {
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        now = now.add(away);
        for (final state in [
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await tester.pump();
        await tester.pump();
      }

      await goAwayFor(const Duration(minutes: 9));
      expect(find.text('the words'), findsOneWidget);
      await goAwayFor(const Duration(minutes: 10));
      expect(find.text('the words'), findsNothing);
      expect(find.text('Hidden note'), findsOneWidget);
      expect(lock.asked, 1);
    });

    testWidgets('any other note just opens', (tester) async {
      final lock = _FakeLock();
      await pumpGate(tester, lock, note: const Note(id: 'n1', title: 'Open'));
      expect(lock.asked, 0);
      expect(find.text('the words'), findsOneWidget);
    });
  });
}
