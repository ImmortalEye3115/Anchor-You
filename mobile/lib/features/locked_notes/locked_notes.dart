import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ids.dart';
import '../../l10n/l10n.dart';
import '../notes/data/repository/notes_repository.dart';
import '../notes/domain/note.dart';
import '../notes/presentation/notes_controller.dart';
import '../tags/data/repository/tags_repository.dart';
import '../tags/domain/tag.dart';

/// Notes are locked by a tag with this name. A tag already syncs, works
/// offline and is in every backup; the app just never lists this one. The
/// names must match `LOCK_TAGS` on the server and `LOCK_TAG_NAMES` in the web
/// app.
const lockTagName = 'Hidden (Anchor You)';

/// Choices from before: the title always shows, and finds the note. Notes may
/// still have these tags, so they are kept out of sight and taken off.
const oldLockTagNames = {
  'Show title (Anchor You)',
  'Searchable (Anchor You)',
};

const _lockTagNames = {lockTagName, ...oldLockTagNames};
const _lockTagColor = '#90A4AE';

bool isLockTag(Tag tag) => _lockTagNames.contains(tag.name);

/// The ids of the tags that lock notes.
@immutable
class LockTags {
  const LockTags({this.lock = const {}});

  factory LockTags.of(List<Tag> tags) => LockTags(
    lock: {
      for (final tag in tags)
        if (tag.name == lockTagName) tag.id,
    },
  );

  final Set<String> lock;

  @override
  bool operator ==(Object other) =>
      other is LockTags && setEquals(other.lock, lock);

  @override
  int get hashCode => Object.hashAllUnordered(lock);
}

/// No value until the tags are read, so nothing shows a locked note early.
final lockTagsProvider = StreamProvider<LockTags>(
  (ref) => ref
      .watch(tagsRepositoryProvider)
      .watchTags()
      .map(LockTags.of)
      .distinct(),
);

extension NoteLock on Note {
  bool isLockedBy(LockTags tags) => tagIds.any(tags.lock.contains);
}

/// The notes with locked ones left out, for the home screen widget.
final openActiveNotesProvider = Provider<AsyncValue<List<Note>>>((ref) {
  final tags = ref.watch(lockTagsProvider).value;
  if (tags == null) return const AsyncLoading();
  return ref
      .watch(allActiveNotesProvider)
      .whenData(
        (notes) => [
          for (final note in notes)
            if (!note.isLockedBy(tags)) note,
        ],
      );
});

/// The notes with only the title and reminder of locked ones, for
/// notifications.
final discreetActiveNotesProvider = Provider<AsyncValue<List<Note>>>((ref) {
  final tags = ref.watch(lockTagsProvider).value;
  if (tags == null) return const AsyncLoading();
  return ref
      .watch(allActiveNotesProvider)
      .whenData(
        (notes) => [
          for (final note in notes)
            if (note.isLockedBy(tags))
              note.copyWith(
                title: note.hasTitle ? note.title : deviceL10n().lockedNote,
                content: null,
              )
            else
              note,
        ],
      );
});

final lockedNotesProvider = Provider<LockedNotes>(LockedNotes.new);

class LockedNotes {
  const LockedNotes(this._ref);

  final Ref _ref;

  Future<void> lock(List<String> noteIds) async {
    if (noteIds.isEmpty) return;
    final tags = _ref.read(tagsRepositoryProvider);
    final notes = _ref.read(notesRepositoryProvider);
    final stored = await tags.getTags();
    var lockId = stored.where((tag) => tag.name == lockTagName).firstOrNull?.id;
    lockId ??= (await tags.createTag(
      Tag(
        id: newId(),
        name: lockTagName,
        color: _lockTagColor,
        isSynced: false,
      ),
    )).id;
    await notes.addTags(noteIds, [lockId]);
    final oldIds = [
      for (final tag in stored)
        if (oldLockTagNames.contains(tag.name)) tag.id,
    ];
    if (oldIds.isNotEmpty) await notes.removeTags(noteIds, oldIds);
  }

  Future<void> removeLock(List<String> noteIds) async {
    final stored = await _ref.read(tagsRepositoryProvider).getTags();
    final ids = [
      for (final tag in stored)
        if (isLockTag(tag)) tag.id,
    ];
    if (noteIds.isEmpty || ids.isEmpty) return;
    await _ref.read(notesRepositoryProvider).removeTags(noteIds, ids);
  }
}
