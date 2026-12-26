import 'package:flutter/material.dart';

import 'tokens/anchor_tokens.dart';

/// Anchor's colors redrawn from the wallpaper's accent [seed]. Note, tag,
/// highlight and status colors keep their meaning, so they stay as they are.
AnchorColors wallpaperColors(Color seed, Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final base = isDark ? AnchorColors.dark : AnchorColors.light;
  // A gray accent would otherwise come out tinted.
  final isGray = HSVColor.fromColor(seed).saturation < 0.05;
  final scheme = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: brightness,
    dynamicSchemeVariant: isGray
        ? DynamicSchemeVariant.monochrome
        : DynamicSchemeVariant.tonalSpot,
  );
  final page = isDark ? scheme.surface : scheme.surfaceContainer;
  final card = isDark ? scheme.surfaceContainer : scheme.surface;
  final plainNote = isDark ? page : card;
  return base.copyWith(
    accentStrong: scheme.primary,
    accentInk: scheme.primary,
    checkMark: scheme.onPrimary,
    appPage: page,
    appSurface: card,
    appText: scheme.onSurface,
    appMuted: scheme.onSurfaceVariant,
    appBorder: scheme.outlineVariant,
    appDivider: Color.lerp(card, scheme.outlineVariant, 0.5),
    appSubtle: scheme.surfaceContainerHigh,
    appSidebar: isDark
        ? scheme.surfaceContainerLowest
        : scheme.surfaceContainerHigh,
    appFieldLine: scheme.outline,
    // Main buttons, New note, the selection bar and toasts.
    appInverse: scheme.primary,
    appOnInverse: scheme.onPrimary,
    // The gray scheme's container is too close to its primary to read.
    appInverseLink: isGray ? scheme.inversePrimary : scheme.primaryContainer,
    appInverseDanger: scheme.errorContainer,
    notes: {
      ...base.notes,
      'none': AnchorNoteColors(
        bg: plainNote,
        surface: isDark ? card : page,
        border: scheme.outlineVariant,
        pattern: plainNote,
        muted: scheme.onSurfaceVariant,
      ),
    },
  );
}
