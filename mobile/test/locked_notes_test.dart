import 'package:anchor/core/session/active_user_id_provider.dart';
import 'package:anchor/core/storage/preferences_repository.dart';
import 'package:anchor/core/theme/app_theme.dart';
import 'package:anchor/features/auth/domain/user.dart';
import 'package:anchor/features/auth/presentation/auth_controller.dart';
import 'package:anchor/features/locked_notes/account_password.dart';
import 'package:anchor/features/locked_notes/lock_preferences.dart';
import 'package:anchor/features/locked_notes/lock_watcher.dart';
import 'package:anchor/features/locked_notes/locked_card_cover.dart';
import 'package:anchor/features/locked_notes/locked_note_gate.dart';
import 'package:anchor/features/locked_notes/locked_notes.dart';
import 'package:anchor/features/locked_notes/notes_pin.dart';
import 'package:anchor/features/locked_notes/screen_lock.dart';
import 'package:anchor/features/locked_notes/unlocked_notes.dart';
import 'package:anchor/features/notes/data/repository/notes_repository.dart';
import 'package:anchor/features/notes/domain/note.dart';
import 'package:anchor/features/notes/presentation/notes_controller.dart';
import 'package:anchor/features/notes/presentation/widgets/note_card.dart';
import 'package:anchor/features/notes/presentation/widgets/note_chips.dart';
import 'package:anchor/features/notes/presentation/widgets/note_more_sheet.dart';
import 'package:anchor/features/tags/data/repository/tags_repository.dart';
import 'package:anchor/features/tags/domain/tag.dart';
import 'package:anchor/features/tags/presentation/tags_controller.dart';
import 'package:anchor/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mocktail/mocktail.dart';

class _MockNotes extends Mock implements NotesRepository {}

class _MockTags extends Mock implements TagsRepository {}

class _MockPreferences extends Mock implements PreferencesRepository {}

class _Defaults extends LockDefaults {
  @override
  Future<LockOptions> build() async => const LockOptions();
}

class _NoUser extends ActiveUserId {
  @override
  String? build() => null;
}

class _FakeLock implements ScreenLock {
  _FakeLock({this.answer = true, this.isSetUp = true});

  bool answer;
  final bool isSetUp;
  int asked = 0;
  final List<bool> private = [];

  @override
  Future<bool> isAvailable() async => isSetUp;

  @override
  Future<bool> confirm(String title) async {
    asked++;
    return answer;
  }

  @override
  Future<void> setPrivate(bool isPrivate) async => private.add(isPrivate);
}

class _FakePassword implements AccountPassword {
  @override
  Future<PasswordAnswer> check(String password) async => switch (password) {
    'secret' => PasswordAnswer.right,
    'offline' => PasswordAnswer.unknown,
    _ => PasswordAnswer.wrong,
  };
}

class _FakePin extends NotesPin {
  _FakePin(this.status);

  final PinStatus status;

  @override
  Future<PinStatus> build() async => status;

  @override
  Future<bool> refresh() async => true;

  @override
  Future<PinAnswer> check(String pin) async => switch (pin) {
    '1234' => (result: PinResult.right, seconds: 0),
    '9999' => (result: PinResult.wait, seconds: 30),
    _ => (result: PinResult.wrong, seconds: 0),
  };
}

class _SignedIn extends AuthController {
  _SignedIn({this.hasPassword = true});

  final bool hasPassword;

  @override
  Future<User?> build() async =>
      User(id: 'u1', email: 'a@b.c', name: 'A', hasPassword: hasPassword);
}

const _lockTag = Tag(id: 'h', name: lockTagName);
const _lockTags = LockTags(lock: {'h'}, showTitle: {'s'});
const _secret = Note(
  id: 'n1',
  title: 'Birthday surprise',
  content: 'A trip to Lisbon',
  tagIds: ['h'],
);
const _titled = Note(
  id: 'n3',
  title: 'Birthday surprise',
  content: 'A trip to Lisbon',
  tagIds: ['h', 's'],
);

void main() {
  setUpAll(() => registerFallbackValue(_lockTag));

  group('the lock tags', () {
    test('are never listed with the other tags', () async {
      final tags = _MockTags();
      when(tags.watchTags).thenAnswer(
        (_) => Stream.value(const [
          _lockTag,
          Tag(id: 's', name: showTitleTagName),
          Tag(id: 't', name: 'trips'),
        ]),
      );
      final container = ProviderContainer(
        overrides: [tagsRepositoryProvider.overrideWithValue(tags)],
      );
      addTearDown(container.dispose);
      container
        ..listen(tagsControllerProvider, (_, _) {})
        ..listen(lockTagsProvider, (_, _) {});
      final shown = await container.read(tagsControllerProvider.future);
      expect(shown.map((tag) => tag.name), ['trips']);
      expect(
        await container.read(lockTagsProvider.future),
        const LockTags(lock: {'h'}, showTitle: {'s'}),
      );
    });

    test('are made once, and follow the choices', () async {
      final tags = _MockTags();
      final notes = _MockNotes();
      final stored = <Tag>[];
      final onNotes = <String, Set<String>>{'n1': {}, 'n2': {}};
      when(tags.getTags).thenAnswer((_) async => [...stored]);
      when(() => tags.createTag(any())).thenAnswer((call) async {
        final tag = call.positionalArguments.single as Tag;
        stored.add(tag);
        return tag;
      });
      when(() => notes.addTags(any(), any())).thenAnswer((call) async {
        for (final id in call.positionalArguments[0] as List<String>) {
          onNotes[id]!.addAll(call.positionalArguments[1] as List<String>);
        }
      });
      when(() => notes.removeTags(any(), any())).thenAnswer((call) async {
        for (final id in call.positionalArguments[0] as List<String>) {
          onNotes[id]!.removeAll(call.positionalArguments[1] as List<String>);
        }
      });
      final container = ProviderContainer(
        overrides: [
          tagsRepositoryProvider.overrideWithValue(tags),
          notesRepositoryProvider.overrideWithValue(notes),
        ],
      );
      addTearDown(container.dispose);
      final locked = container.read(lockedNotesProvider);
      Set<String> namesOn(String noteId) => {
        for (final tag in stored)
          if (onNotes[noteId]!.contains(tag.id)) tag.name,
      };

      await locked.lock(['n1'], const LockOptions(showsTitle: true));
      await locked.lock(['n2'], const LockOptions());
      expect(namesOn('n1'), {lockTagName, showTitleTagName});
      expect(namesOn('n2'), {lockTagName});

      await locked.lock(['n1'], const LockOptions());
      expect(namesOn('n1'), {lockTagName});
      expect(stored, hasLength(2));

      await locked.removeLock(['n1']);
      expect(namesOn('n1'), isEmpty);
      expect(namesOn('n2'), {lockTagName});
    });
  });

  test('widgets leave locked notes out, notifications keep only the reminder '
      'and a title that may show', () async {
    final container = ProviderContainer(
      overrides: [
        lockTagsProvider.overrideWith((ref) => Stream.value(_lockTags)),
        allActiveNotesProvider.overrideWith(
          (ref) => Stream.value(const [
            _secret,
            Note(id: 'n2', title: 'Open'),
            _titled,
          ]),
        ),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(openActiveNotesProvider, (_, _) {})
      ..listen(discreetActiveNotesProvider, (_, _) {});
    await container.read(lockTagsProvider.future);
    await container.read(allActiveNotesProvider.future);
    await Future<void>.delayed(Duration.zero);
    final open = container.read(openActiveNotesProvider).value!;
    expect(open.map((note) => note.id), ['n2']);
    final discreet = container.read(discreetActiveNotesProvider).value!;
    expect(discreet.map((note) => note.title), [
      'Locked note',
      'Open',
      'Birthday surprise',
    ]);
    expect(discreet.first.content, isNull);
    expect(discreet.last.content, isNull);
  });

  group('a card', () {
    Future<void> pumpCard(
      WidgetTester tester,
      NoteCard card, {
      bool isInFlight = false,
    }) => tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 160,
                child: isInFlight ? CardInFlight(child: card) : card,
              ),
            ),
          ),
        ),
      ),
    );

    testWidgets('draws none of a locked note', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpCard(
        tester,
        const NoteCard(note: _secret, tags: [], lock: CardLock.closed),
      );
      expect(find.textContaining('Birthday'), findsNothing);
      expect(find.textContaining('Lisbon'), findsNothing);
      expect(find.byIcon(LucideIcons.lock), findsOneWidget);
      expect(find.bySemanticsLabel('Locked note'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('always shows the tags and the reminder', (tester) async {
      await pumpCard(
        tester,
        NoteCard(
          note: _secret.copyWith(
            reminder: const NoteReminder(remindAt: '2020-01-01T09:00'),
          ),
          tags: const [Tag(id: 't1', name: 'home')],
          lock: CardLock.closed,
        ),
      );
      expect(find.text('home'), findsOneWidget);
      expect(find.byType(ReminderChip), findsOneWidget);
      expect(find.textContaining('Birthday'), findsNothing);
    });

    testWidgets('shows only the title when that is chosen', (tester) async {
      await pumpCard(
        tester,
        const NoteCard(note: _titled, tags: [], lock: CardLock.titled),
      );
      expect(find.text('Birthday surprise'), findsWidgets);
      expect(find.textContaining('Lisbon'), findsNothing);
      expect(find.byIcon(LucideIcons.lock), findsOneWidget);
    });

    testWidgets('shows an unlocked note, and its padlock locks it', (
      tester,
    ) async {
      var opened = 0;
      var relocked = 0;
      await pumpCard(
        tester,
        NoteCard(
          note: _secret,
          tags: const [],
          lock: CardLock.open,
          onTap: () => opened++,
          onRelock: () => relocked++,
        ),
      );
      expect(find.textContaining('Lisbon'), findsOneWidget);
      await tester.tap(find.byIcon(LucideIcons.lockOpen));
      await tester.pumpAndSettle();
      expect((opened, relocked), (0, 1));
      await tester.tap(find.text('Birthday surprise'));
      await tester.pumpAndSettle();
      expect((opened, relocked), (1, 1));
    });

    testWidgets('has no padlock to stretch on its way to the page', (
      tester,
    ) async {
      for (final lock in [CardLock.closed, CardLock.open]) {
        await pumpCard(
          tester,
          NoteCard(note: _secret, tags: const [], lock: lock),
          isInFlight: true,
        );
        expect(find.byIcon(LucideIcons.lock), findsNothing);
        expect(find.byIcon(LucideIcons.lockOpen), findsNothing);
      }
    });
  });

  testWidgets('Show title sits under Remove lock and leaves the sheet open', (
    tester,
  ) async {
    final changes = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showNoteMoreSheet(
              context,
              isPinned: false,
              isLocked: true,
              onShowTitle: changes.add,
              isOwner: true,
              isArchived: false,
              canSeeHistory: true,
              shareCount: 0,
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Show title')).dx,
      greaterThan(tester.getTopLeft(find.text('Remove lock')).dx),
    );
    await tester.tap(find.text('Show title'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show title'));
    await tester.pumpAndSettle();
    expect(changes, [true, false]);
  });

  group('opening a locked note', () {
    late ProviderContainer container;
    late DateTime now;

    /// Lets [time] pass on the clock and for timers alike.
    Future<void> wait(WidgetTester tester, Duration time) async {
      now = now.add(time);
      await tester.pump(time);
      await tester.pump();
    }

    Future<void> pumpGate(
      WidgetTester tester,
      _FakeLock lock, {
      Note note = _secret,
      PinStatus pin = const PinStatus(),
      bool hasPassword = true,
    }) async {
      final preferences = _MockPreferences();
      when(preferences.getLockAfterMinutes).thenAnswer((_) async => null);
      now = DateTime(2026, 12, 26, 12);
      container = ProviderContainer(
        overrides: [
          activeUserIdProvider.overrideWith(_NoUser.new),
          preferencesRepositoryProvider.overrideWithValue(preferences),
          lockDefaultsProvider.overrideWith(_Defaults.new),
          screenLockProvider.overrideWithValue(lock),
          accountPasswordProvider.overrideWithValue(_FakePassword()),
          authControllerProvider.overrideWith(
            () => _SignedIn(hasPassword: hasPassword),
          ),
          notesPinProvider.overrideWith(() => _FakePin(pin)),
          lockTagsProvider.overrideWith((ref) => Stream.value(_lockTags)),
          noteProvider('n1').overrideWith((ref) => Stream.value(note)),
        ],
      );
      addTearDown(container.dispose);
      container.read(unlockedNotesProvider.notifier).clock = () => now;
      await container.read(authControllerProvider.future);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light(),
            builder: (context, child) => LockWatcher(child: child!),
            home: const LockedNoteGate(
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
      container.read(unlockedNotesProvider.notifier).relock('n1');
    });

    testWidgets('shows nothing when that fails, and can be tried again', (
      tester,
    ) async {
      final lock = _FakeLock(answer: false);
      await pumpGate(tester, lock);
      expect(find.text('the words', skipOffstage: false), findsNothing);
      expect(find.text('Locked note'), findsOneWidget);

      lock.answer = true;
      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();
      expect(lock.asked, 2);
      expect(find.text('the words'), findsOneWidget);
      container.read(unlockedNotesProvider.notifier).relock('n1');
    });

    testWidgets('locks after ten minutes without use, and warns before', (
      tester,
    ) async {
      final lock = _FakeLock();
      await pumpGate(tester, lock);
      const minutes = Duration(minutes: 8, seconds: 50);
      await wait(tester, minutes);
      expect(find.text('Stay unlocked'), findsNothing);

      // Any touch starts the ten minutes again.
      await tester.tap(find.text('the words'));
      await wait(tester, minutes);
      expect(find.text('the words'), findsOneWidget);

      await wait(tester, const Duration(seconds: 31));
      await tester.tap(find.text('Stay unlocked'));
      await tester.pump();
      expect(find.text('Stay unlocked'), findsNothing);

      await wait(tester, minutes);
      await wait(tester, const Duration(seconds: 31));
      expect(find.text('Stay unlocked'), findsOneWidget);
      expect(find.text('Locking your notes in 39 seconds'), findsOneWidget);
      await wait(tester, const Duration(seconds: 40));
      expect(find.text('Stay unlocked'), findsNothing);
      expect(find.text('the words'), findsNothing);
      expect(find.text('Locked note'), findsOneWidget);
      expect(container.read(unlockedNotesProvider), isEmpty);
      expect(lock.asked, 1);
    });

    testWidgets('asks for the password on a phone without a lock', (
      tester,
    ) async {
      final lock = _FakeLock(isSetUp: false);
      await pumpGate(tester, lock);
      await tester.pumpAndSettle();
      expect(lock.asked, 0);
      expect(find.text('the words'), findsNothing);
      expect(
        find.text(
          'Will lock again after 10 minutes of inactivity, or when you close '
          'the app.',
        ),
        findsOneWidget,
      );

      Future<void> type(String password) async {
        await tester.enterText(find.byType(TextField), password);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
      }

      await type('wrong');
      expect(find.text('Password incorrect'), findsOneWidget);
      await type('offline');
      expect(
        find.text('Initial setup: Connect to your server to unlock.'),
        findsOneWidget,
      );
      expect(find.text('the words'), findsNothing);
      await type('secret');
      expect(find.text('the words'), findsOneWidget);
      container.read(unlockedNotesProvider.notifier).relock('n1');
      await tester.pumpAndSettle();
    });

    Future<void> type(WidgetTester tester, String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    testWidgets('asks for the PIN there once it is the fallback', (
      tester,
    ) async {
      await pumpGate(
        tester,
        _FakeLock(isSetUp: false),
        pin: const PinStatus(isSet: true, isFallback: true),
      );
      expect(find.text('PIN'), findsOneWidget);
      await type(tester, '0000');
      expect(find.text('PIN incorrect'), findsOneWidget);
      expect(find.text('the words'), findsNothing);
      await type(tester, '1234');
      expect(find.text('the words'), findsOneWidget);
      container.read(unlockedNotesProvider.notifier).relock('n1');
      await tester.pumpAndSettle();
    });

    testWidgets('takes the password when the PIN is forgotten', (
      tester,
    ) async {
      await pumpGate(
        tester,
        _FakeLock(isSetUp: false),
        pin: const PinStatus(isSet: true, isFallback: true),
      );
      await type(tester, '9999');
      expect(find.textContaining('Too many attempts'), findsOneWidget);
      await tester.tap(find.text('Forgot PIN?'));
      await tester.pumpAndSettle();
      expect(find.text('Password'), findsOneWidget);
      expect(find.textContaining('Too many attempts'), findsNothing);
      await type(tester, 'secret');
      expect(find.text('the words'), findsOneWidget);
      container.read(unlockedNotesProvider.notifier).relock('n1');
      await tester.pumpAndSettle();
    });

    testWidgets('asks for the password while the switch is off', (
      tester,
    ) async {
      await pumpGate(
        tester,
        _FakeLock(isSetUp: false),
        pin: const PinStatus(isSet: true),
      );
      expect(find.text('Password'), findsOneWidget);
    });

    testWidgets('sends an account without a password to sign in again', (
      tester,
    ) async {
      await pumpGate(
        tester,
        _FakeLock(isSetUp: false),
        pin: const PinStatus(isSet: true),
        hasPassword: false,
      );
      await tester.tap(find.text('Forgot PIN?'));
      await tester.pumpAndSettle();
      expect(find.text('Sign in again to reset your PIN.'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('asks for a PIN first when nothing could open notes', (
      tester,
    ) async {
      await pumpGate(tester, _FakeLock(isSetUp: false), hasPassword: false);
      // The message's own clock ran out while the page settled.
      await tester.tap(find.text('Unlock'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text('Set a PIN in Settings to use locked notes'),
        findsOneWidget,
      );
      await tester.pumpAndSettle(const Duration(seconds: 11));
    });

    testWidgets('locks at once when all are locked again', (tester) async {
      final lock = _FakeLock();
      await pumpGate(tester, lock);
      container.read(unlockedNotesProvider.notifier).relockAll();
      await tester.pump();
      await tester.pump();
      expect(find.text('the words'), findsNothing);
      expect(lock.private, [true, false]);
    });

    testWidgets('locks while it is open once the app was away for ten '
        'minutes', (tester) async {
      final lock = _FakeLock();
      await pumpGate(tester, lock);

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
      expect(find.text('Locked note'), findsOneWidget);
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
