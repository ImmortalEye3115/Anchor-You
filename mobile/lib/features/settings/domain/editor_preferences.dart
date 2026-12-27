import '../../../core/theme/note_typography.dart';

class EditorPreferences {
  /// Sorts checked items to the bottom.
  final bool sortChecklistItems;

  final NoteTextSize noteTextSize;

  const EditorPreferences({
    this.sortChecklistItems = true,
    this.noteTextSize = NoteTextSize.standard,
  });

  EditorPreferences copyWith({
    bool? sortChecklistItems,
    NoteTextSize? noteTextSize,
  }) {
    return EditorPreferences(
      sortChecklistItems: sortChecklistItems ?? this.sortChecklistItems,
      noteTextSize: noteTextSize ?? this.noteTextSize,
    );
  }
}
