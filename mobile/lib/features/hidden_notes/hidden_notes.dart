import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ids.dart';
import '../../core/session/active_user_id_provider.dart';
import '../../l10n/l10n.dart';
import '../notes/data/repository/notes_repository.dart';
import '../notes/domain/note.dart';
import '../notes/presentation/notes_controller.dart';
import '../tags/data/repository/tags_repository.dart';
import '../tags/domain/tag.dart';
import 'screen_lock.dart';

/// Notes are hidden by a tag with this name. A tag already syncs, works
/// offline and is in every backup; the app just never lists this one. Must
/// match `HIDDEN_TAG_NAME` in the web app.
const hiddenTagName = 'Hidden (Anchor You)';

bool isHiddenTag(Tag tag) => tag.name == hiddenTagName;

/// No value until the tags are read, so nothing shows a hidden note early.
final hiddenTagIdsProvider = StreamProvider<Set<String>>(
  (ref) => ref
      .watch(tagsRepositoryProvider)
      .watchTags()
      .map(
        (tags) => {
          for (final tag in tags)
            if (isHiddenTag(tag)) tag.id,
        },
      ),
);

extension HiddenNote on Note {
  bool isHiddenBy(Set<String> hiddenTagIds) => tagIds.any(hiddenTagIds.contains);
}

/// The notes with hidden ones left out, for the home screen widget.
final openActiveNotesProvider = Provider<AsyncValue<List<Note>>>((ref) {
  final hidden = ref.watch(hiddenTagIdsProvider).value;
  if (hidden == null) return const AsyncLoading();
  return ref
      .watch(allActiveNotesProvider)
      .whenData(
        (notes) => [
          for (final note in notes)
            if (!note.isHiddenBy(hidden)) note,
        ],
      );
});

/// The notes with nothing of a hidden one but its reminder, for notifications.
final discreetActiveNotesProvider = Provider<AsyncValue<List<Note>>>((ref) {
  final hidden = ref.watch(hiddenTagIdsProvider).value;
  if (hidden == null) return const AsyncLoading();
  return ref
      .watch(allActiveNotesProvider)
      .whenData(
        (notes) => [
          for (final note in notes)
            if (note.isHiddenBy(hidden))
              note.copyWith(title: deviceL10n().hiddenNote, content: null)
            else
              note,
        ],
      );
});

final hiddenNotesProvider = Provider<HiddenNotes>(HiddenNotes.new);

class HiddenNotes {
  const HiddenNotes(this._ref);

  final Ref _ref;

  Future<void> setHidden(List<String> noteIds, bool isHidden) async {
    final tags = _ref.read(tagsRepositoryProvider);
    final notes = _ref.read(notesRepositoryProvider);
    final hiddenTags = (await tags.getTags()).where(isHiddenTag).toList();
    if (!isHidden) {
      return notes.removeTags(noteIds, [for (final tag in hiddenTags) tag.id]);
    }
    final tag =
        hiddenTags.firstOrNull ??
        await tags.createTag(
          Tag(
            id: newId(),
            name: hiddenTagName,
            color: '#90A4AE',
            isSynced: false,
          ),
        );
    await notes.addTags(noteIds, [tag.id]);
  }
}

/// The hidden notes someone proved they may read. Each stays open for a while
/// after it is left, and none outlives the app.
final unlockedNotesProvider = NotifierProvider<UnlockedNotes, Set<String>>(
  UnlockedNotes.new,
);

class UnlockedNotes extends Notifier<Set<String>> {
  static const staysOpen = Duration(minutes: 10);

  /// When each unlocked note locks; none for a note that is being read.
  final Map<String, DateTime> _locksAt = {};
  final Set<String> _onScreen = {};
  DateTime? _pausedAt;
  Timer? _timer;

  @override
  Set<String> build() {
    // Someone else signing in starts with everything locked.
    ref.watch(activeUserIdProvider);
    _locksAt.clear();
    _onScreen.clear();
    // Timers may stand still while the app is away, so the clock decides.
    final lifecycle = AppLifecycleListener(
      onPause: () => _pausedAt ??= clock(),
      onResume: _resumed,
    );
    ref.onDispose(() {
      lifecycle.dispose();
      _timer?.cancel();
    });
    return const {};
  }

  @visibleForTesting
  DateTime Function() clock = DateTime.now;

  void unlock(String noteId) {
    _locksAt[noteId] = clock().add(staysOpen);
    state = {...state, noteId};
    _wait();
  }

  void lock(String noteId) {
    _locksAt.remove(noteId);
    if (state.contains(noteId)) state = {...state}..remove(noteId);
    _wait();
  }

  /// The note is on screen: it doesn't lock while someone is writing, and
  /// stays out of screenshots.
  void opened(String noteId) {
    _locksAt.remove(noteId);
    if (_onScreen.add(noteId)) _keepPrivate();
    _wait();
  }

  void left(String noteId) {
    if (!_onScreen.remove(noteId)) return;
    _keepPrivate();
    if (state.contains(noteId)) unlock(noteId);
  }

  void _keepPrivate() => unawaited(
    ref.read(screenLockProvider).setPrivate(_onScreen.isNotEmpty),
  );

  void _resumed() {
    final pausedAt = _pausedAt;
    _pausedAt = null;
    if (pausedAt != null && clock().difference(pausedAt) >= staysOpen) {
      _locksAt.clear();
      state = const {};
    }
    _lockExpired();
  }

  void _lockExpired() {
    final now = clock();
    final expired = {
      for (final MapEntry(key: id, value: at) in _locksAt.entries)
        if (!at.isAfter(now)) id,
    };
    if (expired.isNotEmpty) {
      expired.forEach(_locksAt.remove);
      state = state.difference(expired);
    }
    _wait();
  }

  void _wait() {
    _timer?.cancel();
    _timer = null;
    if (_locksAt.isEmpty) return;
    final next = _locksAt.values.reduce((a, b) => a.isBefore(b) ? a : b);
    final wait = next.difference(clock());
    _timer = Timer(wait.isNegative ? Duration.zero : wait, _lockExpired);
  }
}
