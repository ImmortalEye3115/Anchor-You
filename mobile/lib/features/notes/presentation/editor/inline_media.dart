import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/context_extensions.dart';
import '../../../../core/theme/tokens/anchor_tokens.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../../core/widgets/shimmer.dart';
import '../../../../l10n/l10n.dart';
import '../../data/repository/attachment_file_provider.dart';
import '../../data/repository/note_attachments_repository.dart';
import '../../domain/note_attachment.dart';
import '../../domain/note_blocks.dart';
import '../../domain/note_media.dart';
import '../widgets/audio_card.dart';
import '../widgets/note_surface.dart';
import 'rich_text_editor.dart';

final noteAttachmentsProvider = StreamProvider.autoDispose
    .family<List<NoteAttachment>, String>(
      (ref, noteId) =>
          ref.watch(noteAttachmentsRepositoryProvider).watchAttachments(noteId),
    );

/// A picture or audio on its line in the text.
class InlineMedia extends ConsumerWidget {
  const InlineMedia({
    super.key,
    required this.noteId,
    required this.item,
    required this.appearance,
    required this.onOpen,
  });

  final String noteId;
  final MediaInText item;
  final NoteAppearance appearance;
  final ValueChanged<NoteAttachment> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final media = item.media;
    final attachments = ref.watch(noteAttachmentsProvider(noteId)).value;
    final id = ref.read(noteAttachmentsRepositoryProvider).currentIdOf(media.id);
    NoteAttachment? attachment;
    for (final other in attachments ?? const <NoteAttachment>[]) {
      if (other.id == id) attachment = other;
    }
    final Widget body;
    if (attachment == null) {
      body = _Gone(
        text: attachments == null
            ? media.name
            : context.l10n.mediaGone(media.name),
        appearance: appearance,
      );
    } else if (attachment.isAudio) {
      body = AudioCard(
        key: ValueKey(attachment.id),
        attachment: attachment,
        appearance: appearance,
        onDelete: null,
      );
    } else {
      body = _Picture(attachment: attachment, appearance: appearance);
    }
    final isPicture = attachment?.isImage ?? false;
    final file = attachment;
    return Padding(
      padding: EdgeInsets.only(
        left: media.indent * AnchorTokens.sizeListIndent,
        top: 4,
        bottom: 4,
      ),
      child: Listener(
        onPointerUp: (_) => item.onTouched(),
        child: Stack(
          children: [
            Align(
              alignment: Alignment.topLeft,
              heightFactor: 1,
              child: FractionallySizedBox(
                widthFactor: !isPicture
                    ? null
                    : switch (media.size) {
                        MediaSize.small => 0.48,
                        MediaSize.medium => 0.78,
                        MediaSize.full => 1,
                      },
                alignment: Alignment.topLeft,
                child: Semantics(
                  button: true,
                  label: context.l10n.pictureOpen(media.name),
                  selected: item.isPicked,
                  excludeSemantics: isPicture,
                  child: GestureDetector(
                    onTap: () {
                      // The first tap shows the buttons, the next opens it.
                      if (item.canEdit && !item.isPicked) return item.onPick();
                      if (file != null) onOpen(file);
                    },
                    child: Container(
                      foregroundDecoration: item.isPicked
                          ? BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                AnchorTokens.radiusTile,
                              ),
                              border: Border.all(
                                width: 2,
                                color: context.anchor.accentStrong,
                              ),
                            )
                          : null,
                      child: body,
                    ),
                  ),
                ),
              ),
            ),
            if (item.isPicked)
              Positioned(
                left: 8,
                right: 0,
                top: 8,
                // Smaller where they don't fit, as on a deep indent.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topLeft,
                  child: _Buttons(
                    item: item,
                    hasSizes: isPicture,
                    onOpen: file != null && file.isAudio
                        ? () => onOpen(file)
                        : null,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Picture extends ConsumerWidget {
  const _Picture({required this.attachment, required this.appearance});

  final NoteAttachment attachment;
  final NoteAppearance appearance;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = attachmentFileKeyOf(attachment);
    final loaded = ref.watch(attachmentFileProvider(key));
    final file = loaded.value;
    final radius = BorderRadius.circular(AnchorTokens.radiusTile);
    if (file == null && !loaded.isLoading) {
      return _Gone(
        text: loaded.hasError
            ? context.l10n.mediaNotLoaded(attachment.originalFilename)
            : context.l10n.commonOffline,
        appearance: appearance,
        onRetry: loaded.hasError
            ? () => ref.invalidate(attachmentFileProvider(key))
            : null,
      );
    }
    final placeholder = AspectRatio(
      aspectRatio: 4 / 3,
      child: Shimmer(color: appearance.colors.border.withValues(alpha: 0.6)),
    );
    return ClipRRect(
      borderRadius: radius,
      child: file == null
          ? placeholder
          : LayoutBuilder(
              builder: (context, constraints) => Image.file(
                File(file),
                width: constraints.maxWidth,
                fit: BoxFit.fitWidth,
                cacheWidth:
                    (constraints.maxWidth *
                            MediaQuery.devicePixelRatioOf(context))
                        .ceil(),
                gaplessPlayback: true,
                frameBuilder: (_, child, frame, isSync) =>
                    frame == null && !isSync ? placeholder : child,
                errorBuilder: (context, _, _) => _Gone(
                  text: context.l10n.mediaNotLoaded(
                    attachment.originalFilename,
                  ),
                  appearance: appearance,
                ),
              ),
            ),
    );
  }
}

class _Gone extends StatelessWidget {
  const _Gone({required this.text, required this.appearance, this.onRetry});

  final String text;
  final NoteAppearance appearance;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: appearance.colors.surface,
      borderRadius: BorderRadius.circular(AnchorTokens.radiusTile),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Icon(
          LucideIcons.imageOff,
          size: AnchorTokens.sizeIconSmall,
          color: appearance.colors.muted,
        ),
        Flexible(
          child: Text(
            text,
            style: AppTypography.footnote.copyWith(
              color: appearance.colors.muted,
            ),
          ),
        ),
        if (onRetry != null)
          Pressable(
            style: PressStyle.plain,
            onTap: onRetry,
            semanticLabel: context.l10n.commonTryAgain,
            child: Text(
              context.l10n.commonTryAgain,
              style: AppTypography.footnote.copyWith(
                fontWeight: FontWeight.w600,
                color: context.anchor.appText,
              ),
            ),
          ),
      ],
    ),
  );
}

class _Buttons extends StatelessWidget {
  const _Buttons({
    required this.item,
    required this.hasSizes,
    required this.onOpen,
  });

  final MediaInText item;
  final bool hasSizes;

  /// Null for a picture, which a second tap opens.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = context.anchor;
    final l10n = context.l10n;
    final media = item.media;
    return Container(
      decoration: BoxDecoration(
        color: colors.appSurface,
        borderRadius: BorderRadius.circular(AnchorTokens.radiusPill),
        boxShadow: colors.shadowBar,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasSizes)
            for (final (size, short, label) in [
              (MediaSize.small, 'S', l10n.mediaSizeSmall),
              (MediaSize.medium, 'M', l10n.mediaSizeMedium),
              (MediaSize.full, 'L', l10n.mediaSizeFull),
            ])
              Pressable(
                style: PressStyle.barButton,
                onTap: () {
                  if (size != media.size) item.onChange(size: size);
                },
                semanticLabel: label,
                selected: size == media.size,
                child: SizedBox.square(
                  dimension: AnchorTokens.sizeTargetPhone,
                  child: Center(
                    child: Text(
                      short,
                      style: AppTypography.secondary.copyWith(
                        fontWeight: FontWeight.w600,
                        color: size == media.size
                            ? colors.accentStrong
                            : colors.appMuted,
                      ),
                    ),
                  ),
                ),
              ),
          for (final (icon, label, onPressed) in [
            if (onOpen != null)
              (LucideIcons.maximize2, l10n.pictureOpen(media.name), onOpen),
            (
              LucideIcons.indentDecrease,
              l10n.toolOutdent,
              media.indent == 0
                  ? null
                  : () => item.onChange(indent: media.indent - 1),
            ),
            (
              LucideIcons.indentIncrease,
              l10n.toolIndent,
              media.indent == maxListIndent
                  ? null
                  : () => item.onChange(indent: media.indent + 1),
            ),
            (LucideIcons.scissors, l10n.mediaCut, item.onCut),
            (LucideIcons.copy, l10n.commonCopy, item.onCopy),
            (LucideIcons.x, l10n.mediaTakeOut, item.onRemove),
          ])
            BarButton(
              icon: icon,
              label: label,
              size: BarButtonSize.small,
              onPressed: onPressed,
            ),
        ],
      ),
    );
  }
}
