import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ids.dart';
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

/// The hidden notes someone proved they may read. Each closes again once it
/// is left, and all of them once the app was away for a while.
final unlockedNotesProvider = NotifierProvider<UnlockedNotes, Set<String>>(
  UnlockedNotes.new,
);

class UnlockedNotes extends Notifier<Set<String>> {
  /// Picking a photo or answering a call shouldn't lock the note.
  static const away = Duration(seconds: 30);

  DateTime? _leftAt;

  @override
  Set<String> build() {
    final lifecycle = AppLifecycleListener(
      onPause: () => _leftAt ??= DateTime.now(),
      onResume: () {
        final leftAt = _leftAt;
        _leftAt = null;
        if (leftAt == null || DateTime.now().difference(leftAt) < away) return;
        _set(const {});
      },
    );
    ref.onDispose(lifecycle.dispose);
    return const {};
  }

  void unlock(String noteId) => _set({...state, noteId});

  void lock(String noteId) {
    if (state.contains(noteId)) _set({...state}..remove(noteId));
  }

  void _set(Set<String> next) {
    if (state.isEmpty != next.isEmpty) {
      unawaited(ref.read(screenLockProvider).setPrivate(next.isNotEmpty));
    }
    state = next;
  }
}
