import 'dart:convert';

import 'package:dart_quill_delta/dart_quill_delta.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart';

import '../../domain/markdown/delta_to_markdown.dart';
import '../../domain/markdown/markdown_to_delta.dart';
import '../../domain/note_blocks.dart';

/// A note's text while it is edited as Markdown. Notes are still stored as
/// Quill ops, so every other device sees the usual formatting.
class MarkdownDraft {
  MarkdownDraft(String? content) {
    load(content);
  }

  final TextEditingController controller = TextEditingController();

  String _loadedContent = '';
  String _loadedText = '';

  static bool canEdit(String? content) => canBeMarkdown(decodeNoteOps(content));

  void load(String? content) {
    _loadedContent = content ?? '';
    _loadedText = deltaToMarkdown(decodeNoteOps(content));
    controller.value = TextEditingValue(
      text: _loadedText,
      selection: const TextSelection.collapsed(offset: 0),
    );
  }

  /// The stored form; the very same content when nothing was typed.
  String get content => controller.text == _loadedText
      ? _loadedContent
      : jsonEncode({'ops': markdownToDelta(controller.text)});

  String get plainText => plainTextOf(content);

  bool matches(String? other) => isSameContent(content, other);

  void dispose() => controller.dispose();
}

/// Whether two stored notes read the same, however their ops are split.
bool isSameContent(String? a, String? b) =>
    a == b || _deltaOf(a) == _deltaOf(b);

Delta _deltaOf(String? content) {
  final ops = decodeNoteOps(content);
  if (ops.isEmpty) return Document().toDelta();
  try {
    return Document.fromJson(ops).toDelta();
  } catch (_) {
    return Document().toDelta();
  }
}
