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
/// offline and is in every backup; the app just never lists this one or the
/// two for the lock's choices. The names must match `LOCK_TAGS` on the server
/// and `LOCK_TAG_NAMES` in the web app.
const lockTagName = 'Hidden (Anchor You)';
const showTitleTagName = 'Show title (Anchor You)';
const searchableTagName = 'Searchable (Anchor You)';

const _lockTagNames = {lockTagName, showTitleTagName, searchableTagName};
const _lockTagColor = '#90A4AE';

bool isLockTag(Tag tag) => _lockTagNames.contains(tag.name);

@immutable
class LockOptions {
  const LockOptions({this.showsTitle = false, this.isSearchable = false});

  /// The title stays readable on the card and in reminders.
  final bool showsTitle;

  /// A search finds the note, by its title only.
  final bool isSearchable;

  LockOptions copyWith({bool? showsTitle, bool? isSearchable}) => LockOptions(
    showsTitle: showsTitle ?? this.showsTitle,
    isSearchable: isSearchable ?? this.isSearchable,
  );

  @override
  bool operator ==(Object other) =>
      other is LockOptions &&
      other.showsTitle == showsTitle &&
      other.isSearchable == isSearchable;

  @override
  int get hashCode => Object.hash(showsTitle, isSearchable);
}

/// The ids of the tags that lock notes.
@immutable
class LockTags {
  const LockTags({
    this.lock = const {},
    this.showTitle = const {},
    this.searchable = const {},
  });

  factory LockTags.of(List<Tag> tags) {
    Set<String> named(String name) => {
      for (final tag in tags)
        if (tag.name == name) tag.id,
    };
    return LockTags(
      lock: named(lockTagName),
      showTitle: named(showTitleTagName),
      searchable: named(searchableTagName),
    );
  }

  final Set<String> lock;
  final Set<String> showTitle;
  final Set<String> searchable;

  @override
  bool operator ==(Object other) =>
      other is LockTags &&
      setEquals(other.lock, lock) &&
      setEquals(other.showTitle, showTitle) &&
      setEquals(other.searchable, searchable);

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(lock),
    Object.hashAllUnordered(showTitle),
    Object.hashAllUnordered(searchable),
  );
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

  LockOptions lockOptionsBy(LockTags tags) => LockOptions(
    showsTitle: tagIds.any(tags.showTitle.contains),
    isSearchable: tagIds.any(tags.searchable.contains),
  );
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

/// The notes with nothing of a locked one but its reminder, and its title when
/// that may show, for notifications.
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
                title: note.lockOptionsBy(tags).showsTitle && note.hasTitle
                    ? note.title
                    : deviceL10n().lockedNote,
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

  /// Locks the notes, or changes the choices of locked ones.
  Future<void> lock(List<String> noteIds, LockOptions options) async {
    if (noteIds.isEmpty) return;
    final tags = _ref.read(tagsRepositoryProvider);
    final notes = _ref.read(notesRepositoryProvider);
    final stored = (await tags.getTags()).where(isLockTag).toList();

    Future<String> idFor(String name) async {
      for (final tag in stored) {
        if (tag.name == name) return tag.id;
      }
      final tag = await tags.createTag(
        Tag(id: newId(), name: name, color: _lockTagColor, isSynced: false),
      );
      return tag.id;
    }

    final wanted = {
      lockTagName,
      if (options.showsTitle) showTitleTagName,
      if (options.isSearchable) searchableTagName,
    };
    final unwantedIds = [
      for (final tag in stored)
        if (!wanted.contains(tag.name)) tag.id,
    ];
    await notes.addTags(noteIds, [for (final name in wanted) await idFor(name)]);
    if (unwantedIds.isNotEmpty) await notes.removeTags(noteIds, unwantedIds);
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
