import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/motion/haptics.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/context_extensions.dart';
import '../../core/theme/note_typography.dart';
import '../../core/theme/tokens/anchor_tokens.dart';
import '../../core/widgets/anchor_dialog.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/l10n.dart';
import 'look.dart';
import 'look_controller.dart';
import 'theme_colors.dart';

class FontList extends ConsumerStatefulWidget {
  const FontList({super.key});

  @override
  ConsumerState<FontList> createState() => _FontListState();
}

class _FontListState extends ConsumerState<FontList> {
  bool _isUploading = false;
  bool _isSaving = false;

  LookController get _look => ref.read(lookControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final look = _look;
    await look.refresh();
    await look.loadFonts();
  }

  Future<void> _setDefault(String id, String name) async {
    setState(() => _isSaving = true);
    Haptics.selection();
    final before = await _look.setDefaultFont(id);
    if (!mounted) return;
    setState(() => _isSaving = false);
    showDefaultSaved(
      context,
      before: before,
      message: context.l10n.fontDefaultSet(name),
      onUndo: _look.undoFont,
    );
  }

  Future<void> _upload() async {
    // Phones disagree about what kind of file a font is, so it shows them all.
    final files = await FilePicker.pickFiles();
    final picked = [
      for (final file in files)
        if (file.path case final path?) (path: path, name: file.name),
    ];
    if (picked.isEmpty || !mounted) return;
    setState(() => _isUploading = true);
    final (font, failure) = await _look.uploadFont(picked);
    if (!mounted) return;
    setState(() => _isUploading = false);
    final l10n = context.l10n;
    AppSnackbar.show(
      context,
      switch (failure) {
        null => l10n.fontAdded(font!.name),
        FontUploadFailure.notAFont => l10n.fontNotAFont,
        FontUploadFailure.failed => l10n.fontNotUploaded,
      },
      kind: failure == null ? SnackbarKind.success : SnackbarKind.error,
    );
  }

  Future<void> _delete(UploadedFont font) async {
    final l10n = context.l10n;
    var isDeleted = true;
    await showAnchorDialog(
      context,
      title: l10n.fontDeleteTitle(font.name),
      message: l10n.fontDeleteMessage,
      confirmLabel: l10n.fontDeleteConfirm,
      busyLabel: l10n.fontDeleting,
      isDanger: true,
      onConfirm: () async => isDeleted = await _look.deleteFont(font.id),
    );
    if (isDeleted || !mounted) return;
    AppSnackbar.show(context, l10n.fontNotDeleted, kind: SnackbarKind.error);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final look = ref.watch(lookControllerProvider);
    Widget row(String id, String name, {UploadedFont? upload}) => _FontRow(
      name: name,
      font: look.fontNamed(id),
      isPicked: look.fontId == id,
      isDefault: look.defaultFontId == id,
      onTap: () {
        Haptics.selection();
        _look.pickFont(id);
      },
      onStar:
          _isSaving || (look.defaultFontId == id && look.fontId == id)
          ? null
          : () => _setDefault(id, name),
      onDelete: upload == null ? null : () => _delete(upload),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final font in NoteFont.values) row(font.id, font.labelIn(l10n)!),
        for (final font in look.uploads) row(font.id, font.name, upload: font),
        const SizedBox(height: 12),
        Row(
          spacing: 12,
          children: [
            AppButton(
              label: l10n.fontUpload,
              icon: LucideIcons.upload,
              kind: AppButtonKind.secondary,
              size: AppButtonSize.small,
              isExpanded: false,
              isBusy: _isUploading,
              busyLabel: l10n.fontUploading,
              onPressed: _upload,
            ),
            Expanded(
              child: Text(
                l10n.fontUploadHelp,
                style: AppTypography.footnote.copyWith(
                  color: context.anchor.appMuted,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _FontRow extends StatelessWidget {
  const _FontRow({
    required this.name,
    required this.font,
    required this.isPicked,
    required this.isDefault,
    required this.onTap,
    required this.onStar,
    required this.onDelete,
  });

  final String name;

  /// Null while it isn't on this phone.
  final NoteFont? font;
  final bool isPicked;
  final bool isDefault;
  final VoidCallback onTap;
  final VoidCallback? onStar;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.anchor;
    final l10n = context.l10n;
    final radius = BorderRadius.circular(AnchorTokens.radiusLg);
    return Row(
      children: [
        Expanded(
          child: Pressable(
            style: PressStyle.row,
            tintRadius: radius,
            onTap: onTap,
            semanticLabel: name,
            selected: isPicked,
            child: Container(
              constraints: const BoxConstraints(
                minHeight: AnchorTokens.sizeTargetTouch,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                borderRadius: radius,
                color: isPicked ? colors.appText.withValues(alpha: 0.06) : null,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.row.copyWith(
                        fontFamily: font?.family,
                        fontFamilyFallback: font?.fallback,
                        fontWeight: isPicked
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: colors.appText,
                      ),
                    ),
                  ),
                  if (isPicked)
                    Icon(
                      LucideIcons.check,
                      size: AnchorTokens.sizeIconMedium,
                      color: colors.accentStrong,
                    ),
                ],
              ),
            ),
          ),
        ),
        if (onDelete != null)
          BarButton(
            icon: LucideIcons.trash2,
            label: l10n.fontDelete(name),
            size: BarButtonSize.medium,
            color: colors.appMuted,
            onPressed: onDelete,
          ),
        Pressable(
          style: PressStyle.barButton,
          onTap: onStar,
          semanticLabel: l10n.fontUseEverywhere(name),
          selected: isDefault,
          child: SizedBox.square(
            dimension: AnchorTokens.sizeTargetTouch,
            child: Icon(
              isDefault ? Icons.star_rounded : Icons.star_outline_rounded,
              size: AnchorTokens.sizeIconLarge,
              color: isDefault ? colors.accentStrong : colors.appMuted,
            ),
          ),
        ),
      ],
    );
  }
}
