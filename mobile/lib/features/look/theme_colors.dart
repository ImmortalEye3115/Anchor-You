import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:lucide_icons_flutter/lucide_icons_600.dart';

import '../../core/motion/haptics.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/context_extensions.dart';
import '../../core/theme/tokens/anchor_tokens.dart';
import '../../core/widgets/anchor_dialog.dart';
import '../../core/widgets/anchor_logo.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/l10n.dart';
import '../material_you/material_you_controller.dart';
import 'custom_color_sheet.dart';
import 'look.dart';
import 'look_controller.dart';

String themeNameIn(AppLocalizations l10n, String theme) => switch (theme) {
  originalTheme => l10n.themeOriginal,
  blueTheme => l10n.themeBlue,
  '#6750A4' => l10n.themePurple,
  '#A13F6C' => l10n.themePink,
  '#B3261E' => l10n.themeRed,
  '#8A5A00' => l10n.themeAmber,
  '#386A20' => l10n.themeGreen,
  '#006A6A' => l10n.themeTeal,
  _ => theme,
};

/// The message after a default was saved, or that it wasn't.
void showDefaultSaved(
  BuildContext context, {
  required LookDefaults? before,
  required String message,
  required Future<bool> Function(LookDefaults before) onUndo,
}) {
  final l10n = context.l10n;
  if (before == null) {
    AppSnackbar.show(context, l10n.lookNotSaved, kind: SnackbarKind.error);
    return;
  }
  AppSnackbar.show(
    context,
    message,
    kind: SnackbarKind.success,
    actionLabel: l10n.commonUndo,
    onAction: () async {
      if (await onUndo(before) || !context.mounted) return;
      AppSnackbar.show(context, l10n.lookNotUndone, kind: SnackbarKind.error);
    },
  );
}

class ThemeColors extends ConsumerStatefulWidget {
  const ThemeColors({super.key});

  @override
  ConsumerState<ThemeColors> createState() => _ThemeColorsState();
}

class _ThemeColorsState extends ConsumerState<ThemeColors> {
  bool _isSaving = false;

  LookController get _look => ref.read(lookControllerProvider.notifier);

  Future<void> _pickCustom(String theme) async {
    final picked = await showCustomColorSheet(
      context,
      seedOf(theme) ?? seedOf(blueTheme)!,
    );
    if (picked != null) await _look.pickTheme(picked);
  }

  Future<void> _setDefault(String? theme, String message) async {
    setState(() => _isSaving = true);
    final before = await _look.setDefaultTheme(theme);
    if (!mounted) return;
    setState(() => _isSaving = false);
    showDefaultSaved(
      context,
      before: before,
      message: message,
      onUndo: _look.undoTheme,
    );
  }

  Future<void> _restore() async {
    final l10n = context.l10n;
    final isSure = await showAnchorDialog(
      context,
      title: l10n.themeRestoreTitle,
      message: l10n.themeRestoreMessage,
      confirmLabel: l10n.themeRestore,
    );
    if (isSure && mounted) await _setDefault(null, l10n.themeRestored);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.anchor;
    final l10n = context.l10n;
    final look = ref.watch(lookControllerProvider);
    final usesWallpaper = ref.watch(
      materialYouControllerProvider.select((state) => state.seed != null),
    );
    final theme = look.theme;
    final isDefault = theme == look.defaultTheme;
    final name = themeNameIn(l10n, theme);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final value in [
              ...themeSwatches,
              if (!themeSwatches.contains(theme)) theme,
            ])
              _Swatch(
                theme: value,
                label: themeNameIn(l10n, value),
                isPicked: !usesWallpaper && value == theme,
                onTap: () {
                  Haptics.selection();
                  _look.pickTheme(value);
                },
              ),
            Pressable(
              style: PressStyle.thumb,
              onTap: () => _pickCustom(theme),
              semanticLabel: l10n.customColor,
              child: Container(
                width: _Swatch.size,
                height: _Swatch.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.appText.withValues(alpha: 0.08),
                ),
                child: Icon(
                  LucideIcons.plus,
                  size: AnchorTokens.sizeIconMedium,
                  color: colors.appMuted,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          spacing: 12,
          children: [
            const AnchorLogo(size: AnchorLogo.drawer, isRaised: false),
            Expanded(
              child: Text(
                usesWallpaper
                    ? l10n.themeIsWallpaper(
                        themeNameIn(l10n, look.defaultTheme),
                      )
                    : isDefault
                    ? l10n.themeIsDefault(name)
                    : l10n.themeIsHere(
                        name,
                        themeNameIn(l10n, look.defaultTheme),
                      ),
                style: AppTypography.footnote.copyWith(color: colors.appMuted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            AppButton(
              label: l10n.themeSetDefault,
              kind: AppButtonKind.secondary,
              size: AppButtonSize.small,
              isExpanded: false,
              onPressed: usesWallpaper || isDefault || _isSaving
                  ? null
                  : () => _setDefault(theme, l10n.themeDefaultSet(name)),
            ),
            AppButton(
              label: l10n.themeRestore,
              kind: AppButtonKind.secondary,
              size: AppButtonSize.small,
              isExpanded: false,
              onPressed:
                  _isSaving ||
                      (look.defaultTheme == blueTheme && theme == blueTheme)
                  ? null
                  : _restore,
            ),
          ],
        ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.theme,
    required this.label,
    required this.isPicked,
    required this.onTap,
  });

  static const size = AnchorTokens.sizeControlMedium;

  static const _white = Color(0xFFFFFFFF);

  final String theme;
  final String label;
  final bool isPicked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = seedOf(theme);
    final isPale = color != null && color.computeLuminance() > 0.5;
    return Pressable(
      style: PressStyle.thumb,
      onTap: onTap,
      semanticLabel: label,
      selected: isPicked,
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            width: 2,
            color: isPicked
                ? context.anchor.accentStrong
                : const Color(0x00000000),
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            border: Border.all(
              color: context.anchor.appText.withValues(alpha: 0.12),
            ),
            gradient: color == null
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFEF8354),
                      Color(0xFFEF8354),
                      Color(0xFF2D3142),
                      Color(0xFF2D3142),
                    ],
                    stops: [0, 0.5, 0.5, 1],
                  )
                : null,
          ),
          child: isPicked
              ? Icon(
                  LucideIcons600.check,
                  size: AnchorTokens.sizeIconSmall,
                  color: isPale ? const Color(0xFF000000) : _white,
                )
              : null,
        ),
      ),
    );
  }
}
