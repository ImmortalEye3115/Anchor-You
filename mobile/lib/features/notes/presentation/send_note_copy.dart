import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/logging/log_tags.dart';
import '../../../core/theme/anchor_icons.dart';
import '../../../core/theme/tokens/anchor_tokens.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../core/widgets/choice_sheet.dart';
import '../../../l10n/l10n.dart';
import '../../look/font_files.dart';
import '../../look/look_controller.dart';
import '../data/note_copy_files.dart';
import '../data/repository/attachment_file_provider.dart';
import '../data/repository/note_attachments_repository.dart';
import '../domain/note_attachment.dart';
import '../domain/note_copy.dart';

enum CopyFormat { text, textFile, markdown, pdf }

/// Asks for a format, then opens the phone's share menu with the note as it is
/// on screen.
Future<void> sendNoteCopy(
  BuildContext context,
  WidgetRef ref, {
  required String noteId,
  required String title,
  required String? content,
}) async {
  final l10n = context.l10n;
  final format = await showChoiceSheet<CopyFormat>(
    context,
    title: l10n.sendCopy,
    choices: [
      SheetChoice(
        value: CopyFormat.text,
        icon: LucideIcons.text,
        label: l10n.sendCopyText,
      ),
      SheetChoice(
        value: CopyFormat.textFile,
        icon: LucideIcons.fileText,
        label: l10n.sendCopyTextFile,
      ),
      SheetChoice(
        value: CopyFormat.markdown,
        icon: AnchorIcons.markdown,
        label: l10n.sendCopyMarkdown,
      ),
      SheetChoice(
        value: CopyFormat.pdf,
        icon: LucideIcons.fileType,
        label: l10n.sendCopyPdf,
      ),
    ],
  );
  if (format == null || !context.mounted) return;

  void fail(String message) {
    if (context.mounted) {
      AppSnackbar.show(context, message, kind: SnackbarKind.error);
    }
  }

  try {
    final note = NoteCopy(
      title: title,
      content: content,
      files: await ref
          .read(noteAttachmentsRepositoryProvider)
          .watchAttachments(noteId)
          .first,
    );
    if (!context.mounted) return;
    await SharePlus.instance.share(await _copyOf(note, format, ref));
  } on _MissingFile {
    fail(l10n.sendCopyMissingFiles);
  } catch (error) {
    AppLogger.instance.warn(
      LogTags.notes,
      'Sending a copy failed',
      error: error,
    );
    fail(l10n.sendCopyFailed);
  }
}

class _MissingFile implements Exception {
  const _MissingFile();
}

Future<ShareParams> _copyOf(
  NoteCopy note,
  CopyFormat format,
  WidgetRef ref,
) async {
  final name = fileNameOf(note.title);

  /// Where each of [files] is on this phone.
  Future<Map<String, String>> pathsOf(Iterable<NoteAttachment> files) async => {
    for (final file in files)
      file.id:
          await ref.read(
            attachmentFileProvider(attachmentFileKeyOf(file)).future,
          ) ??
          (throw const _MissingFile()),
  };

  switch (format) {
    case CopyFormat.text:
      return ShareParams(text: noteToText(note));
    case CopyFormat.textFile:
      final file = await writeTextCopy('$name.txt', '${noteToText(note)}\n');
      return ShareParams(files: [XFile(file.path, mimeType: 'text/plain')]);
    case CopyFormat.markdown:
      final copy = noteToMarkdown(note);
      if (copy.files.isEmpty) {
        final file = await writeTextCopy('$name.md', copy.markdown);
        return ShareParams(
          files: [XFile(file.path, mimeType: 'text/markdown')],
        );
      }
      final paths = await pathsOf(note.files);
      final file = await writeZipCopy(name, copy.markdown, {
        for (final entry in copy.files) entry.path: paths[entry.file.id]!,
      });
      return ShareParams(
        files: [XFile(file.path, mimeType: 'application/zip')],
      );
    case CopyFormat.pdf:
      final look = ref.read(lookControllerProvider);
      final file = await writePdfCopy(
        name,
        title: note.title.trim(),
        blocks: noteToPdfBlocks(
          note,
          pictures: await pathsOf(note.files.where((file) => file.isImage)),
          highlights: {
            for (final MapEntry(key: name, value: color)
                in AnchorColors.light.highlights.entries)
              name: color.fill.toARGB32(),
          },
        ),
        fonts: await fontFilesOf(look),
        scale: look.font.editorScale,
      );
      return ShareParams(
        files: [XFile(file.path, mimeType: 'application/pdf')],
      );
  }
}
