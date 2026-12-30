import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/motion/animated_resize.dart';
import '../../../../core/motion/haptics.dart';
import '../../../../core/motion/springs.dart';
import '../../../../core/storage/preferences_repository.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/context_extensions.dart';
import '../../../../core/theme/tokens/anchor_tokens.dart';
import '../../../../core/widgets/anchor_dialog.dart';
import '../../../../core/widgets/app_snackbar.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../../l10n/l10n.dart';
import '../../data/repository/note_attachments_repository.dart';
import '../../domain/note_attachment.dart';
import '../note_labels.dart';
import '../note_morph_route.dart';
import 'attachment_tile.dart';
import 'audio_card.dart';
import 'note_surface.dart';
import 'picture_tile.dart';
import 'picture_viewer.dart';

class NoteAttachmentsStrip extends ConsumerStatefulWidget {
  const NoteAttachmentsStrip({
    super.key,
    required this.noteId,
    required this.appearance,
    required this.canEdit,
    required this.isOwner,
    required this.onAdd,
    this.isStartedEmpty = false,
    this.currentUserId,
    this.isInText,
    this.onRemoveFromText,
  });

  final String noteId;
  final NoteAppearance appearance;
  final bool canEdit;
  final bool isOwner;
  final String? currentUserId;
  final VoidCallback onAdd;

  /// The note was new, so it has no files until some are added.
  final bool isStartedEmpty;
  final bool Function(String attachmentId)? isInText;

  /// Takes a deleted file out of the text; the answer puts it back.
  final VoidCallback? Function(String attachmentId)? onRemoveFromText;

  @override
  ConsumerState<NoteAttachmentsStrip> createState() =>
      NoteAttachmentsStripState();
}

class NoteAttachmentsStripState extends ConsumerState<NoteAttachmentsStrip> {
  /// Attachments deleted while their Undo snackbar shows.
  final Set<String> _pendingRemovalIds = {};

  bool _loaded = false;
  String _shown = '';
  late final Stream<List<NoteAttachment>> _stream = ref
      .read(noteAttachmentsRepositoryProvider)
      .watchAttachments(widget.noteId);

  bool _canDelete(NoteAttachment attachment) {
    if (!widget.canEdit) return false;
    if (widget.isOwner ||
        attachment.isPendingUpload ||
        attachment.isUploadFailed) {
      return true;
    }
    return widget.currentUserId != null &&
        attachment.uploadedByUserId == widget.currentUserId;
  }

  bool _isPendingRemoval(NoteAttachment attachment) {
    final repo = ref.read(noteAttachmentsRepositoryProvider);
    return _pendingRemovalIds.any(
      (id) => repo.currentIdOf(id) == attachment.id,
    );
  }

  Future<void> _delete(NoteAttachment attachment) async {
    if (widget.isInText?.call(attachment.id) ?? false) {
      final l10n = context.l10n;
      final isSure = await showAnchorDialog(
        context,
        title: l10n.mediaDeleteTitle(attachment.originalFilename),
        message: l10n.mediaDeleteMessage,
        confirmLabel: l10n.mediaDelete,
        isDanger: true,
      );
      if (!isSure || !mounted) return;
    }
    final putBack = widget.onRemoveFromText?.call(attachment.id);
    Haptics.light();
    final repo = ref.read(noteAttachmentsRepositoryProvider);
    final noteId = widget.noteId;
    setState(() => _pendingRemovalIds.add(attachment.id));
    AppSnackbar.show(
      context,
      attachmentDeletedLabel(attachment.kind, context.l10n),
      actionLabel: context.l10n.commonUndo,
      onAction: () {
        if (mounted) setState(() => _pendingRemovalIds.remove(attachment.id));
        putBack?.call();
      },
      onClosed: (undone) {
        if (!undone) unawaited(repo.deleteAttachment(noteId, attachment.id));
      },
    );
  }

  /// Opens the viewer from the text.
  void open(NoteAttachment attachment) {
    for (final file in _files) {
      if (file.id == attachment.id) return _open(file);
    }
  }

  /// Pictures, then audio: one gallery in the order of the strip.
  List<NoteAttachment> _files = const [];

  void _open(NoteAttachment attachment) {
    Haptics.light();
    showPictureViewer(
      context,
      noteId: widget.noteId,
      files: _files,
      initial: _files.indexOf(attachment),
      canDelete: _canDelete,
      onDelete: _delete,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isFolded = ref.watch(isMediaFoldedProvider);
    return StreamBuilder<List<NoteAttachment>>(
      stream: _stream,
      builder: (context, snapshot) {
        final all = (snapshot.data ?? const <NoteAttachment>[])
            .where((attachment) => !_isPendingRemoval(attachment))
            .toList();
        final pictures = all.where((attachment) => attachment.isImage).toList();
        final audioFiles = all
            .where((attachment) => attachment.isAudio)
            .toList();
        _files = [...pictures, ...audioFiles];
        final first = !_loaded && snapshot.hasData;
        if (snapshot.hasData) _loaded = true;
        final shown = all.map((attachment) => attachment.id).join(',');
        if (shown != _shown) {
          _shown = shown;
          NoteMorphRoute.refreshOf(context);
        }
        final tiles = <Widget>[
          for (final picture in pictures)
            PictureTile(
              key: ValueKey(picture.id),
              attachment: picture,
              appearance: widget.appearance,
              onOpen: () => _open(picture),
              onDelete: _canDelete(picture) ? () => _delete(picture) : null,
            ),
          for (final audio in audioFiles)
            AudioCard(
              key: ValueKey(audio.id),
              attachment: audio,
              appearance: widget.appearance,
              onOpen: () => _open(audio),
              onDelete: _canDelete(audio) ? () => _delete(audio) : null,
            ),
          if (widget.canEdit && all.isNotEmpty)
            _AddTile(appearance: widget.appearance, onTap: widget.onAdd),
        ];
        return AnimatedResize(
          duration: first ? Duration.zero : Spring.smooth.duration,
          curve: Spring.smooth.curve,
          alignment: Alignment.topCenter,
          child: all.isEmpty
              ? widget.canEdit && (snapshot.hasData || widget.isStartedEmpty)
                    ? AddMediaButton(
                        appearance: widget.appearance,
                        onTap: widget.onAdd,
                      )
                    : const SizedBox(width: double.infinity)
              : Padding(
                  padding: EdgeInsets.only(bottom: context.density.space16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Heading(
                        count: all.length,
                        isFolded: isFolded,
                        color: widget.appearance.colors.muted,
                      ),
                      if (!isFolded)
                        SizedBox(
                          height: AttachmentTile.height + 8,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding:
                                const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 4,
                                ) +
                                context.safeSides,
                            physics: const BouncingScrollPhysics(),
                            itemCount: tiles.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 8),
                            itemBuilder: (_, i) => tiles[i],
                          ),
                        ),
                    ],
                  ),
                ),
        );
      },
    );
  }
}

/// Whether the pictures and audio over the text are folded, on this phone.
final isMediaFoldedProvider = NotifierProvider<IsMediaFolded, bool>(
  IsMediaFolded.new,
);

class IsMediaFolded extends Notifier<bool> {
  /// Set before the stored choice was read, which then comes too late.
  bool _isChosen = false;

  @override
  bool build() {
    unawaited(_load());
    return false;
  }

  Future<void> _load() async {
    try {
      final isFolded = await ref
          .read(preferencesRepositoryProvider)
          .getMediaFolded();
      if (ref.mounted && isFolded && !_isChosen) state = true;
    } catch (_) {
      // Stays open.
    }
  }

  /// So that a file that was just added is in sight.
  Future<void> unfold() async {
    _isChosen = true;
    state = false;
    try {
      await ref.read(preferencesRepositoryProvider).setMediaFolded(false);
    } catch (_) {
      // Open for now.
    }
  }

  Future<void> toggle() async {
    _isChosen = true;
    state = !state;
    await ref.read(preferencesRepositoryProvider).setMediaFolded(state);
  }
}

class _Heading extends ConsumerWidget {
  const _Heading({
    required this.count,
    required this.isFolded,
    required this.color,
  });

  final int count;
  final bool isFolded;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Pressable(
      style: PressStyle.plain,
      onTap: () {
        Haptics.selection();
        ref.read(isMediaFoldedProvider.notifier).toggle();
      },
      semanticLabel: isFolded ? l10n.mediaShow(count) : l10n.mediaHide(count),
      child: Padding(
        padding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8) +
            context.safeSides,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            Text(
              l10n.mediaCount(count),
              style: AppTypography.footnote.tabular.copyWith(
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            AnimatedRotation(
              turns: isFolded ? -0.25 : 0,
              duration: context.motion(AnchorTokens.motionDurationFade),
              child: Icon(
                LucideIcons.chevronDown,
                size: AnchorTokens.sizeIconSmall,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Takes the strip's place while the note has no pictures or audio.
class AddMediaButton extends StatelessWidget {
  const AddMediaButton({
    super.key,
    required this.appearance,
    required this.onTap,
  });

  final NoteAppearance appearance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = appearance.colors.muted;
    return Padding(
      padding: EdgeInsets.only(bottom: context.density.space16),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Pressable(
          style: PressStyle.plain,
          onTap: onTap,
          semanticLabel: context.l10n.attachmentAddLabel,
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8) +
                context.safeSides,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                Icon(
                  LucideIcons.plus,
                  size: AnchorTokens.sizeIconSmall,
                  color: color,
                ),
                Text(
                  context.l10n.mediaAdd,
                  style: AppTypography.footnote.copyWith(
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.appearance, required this.onTap});

  final NoteAppearance appearance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      style: PressStyle.button,
      onTap: onTap,
      semanticLabel: context.l10n.attachmentAddLabel,
      child: Container(
        width: AttachmentTile.height,
        height: AttachmentTile.height,
        decoration: BoxDecoration(
          color: appearance.colors.surface.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(AnchorTokens.radiusTile),
          border: Border.all(
            color: appearance.colors.border.withValues(alpha: 0.9),
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 4,
          children: [
            Icon(
              LucideIcons.plus,
              size: AnchorTokens.sizeIconMedium,
              color: appearance.colors.muted,
            ),
            Text(
              context.l10n.attachmentAdd,
              style: AppTypography.footnote.copyWith(
                fontWeight: FontWeight.w600,
                color: appearance.colors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
