import 'package:flutter/material.dart';

/// The app icon in a theme's colors, in the tones of the one on the home
/// screen. A theme without it shows Anchor's original icon.
@immutable
class LogoColors extends ThemeExtension<LogoColors> {
  const LogoColors({
    required this.page,
    required this.head,
    required this.lines,
    required this.anchor,
  });

  static const blueSeed = Color(0xFF374A8B);

  static const _blue = LogoColors(
    page: Color(0xFFBCCBFF),
    head: blueSeed,
    lines: Color(0xFFDEE1F8),
    anchor: Color(0xFF2D3141),
  );
  static const _gray = LogoColors(
    page: Color(0xFFC6C6C6),
    head: Color(0xFF474747),
    lines: Color(0xFFE2E2E2),
    anchor: Color(0xFF303030),
  );
  static const _darkGray = LogoColors(
    page: Color(0xFF303030),
    head: Color(0xFFC6C6C6),
    lines: Color(0xFFABABAB),
    anchor: Color(0xFFE2E2E2),
  );

  factory LogoColors.of(Color seed, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    if (HSVColor.fromColor(seed).saturation < 0.05) {
      return isDark ? _darkGray : _gray;
    }
    if (seed == blueSeed && !isDark) return _blue;
    final light = ColorScheme.fromSeed(seedColor: seed);
    final dark = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.dark,
    );
    return isDark
        ? LogoColors(
            page: dark.onPrimary,
            head: dark.primary,
            // A little below the 80 of its tones, toward the 40.
            lines: Color.lerp(dark.secondary, light.secondary, 0.25)!,
            anchor: dark.primaryFixed,
          )
        : LogoColors(
            page: light.primaryFixedDim,
            head: light.onPrimaryFixedVariant,
            lines: light.secondaryFixed,
            anchor: dark.onSecondary,
          );
  }

  final Color page;
  final Color head;
  final Color lines;
  final Color anchor;

  @override
  LogoColors copyWith() => this;

  @override
  LogoColors lerp(LogoColors? other, double t) => other == null
      ? this
      : LogoColors(
          page: Color.lerp(page, other.page, t)!,
          head: Color.lerp(head, other.head, t)!,
          lines: Color.lerp(lines, other.lines, t)!,
          anchor: Color.lerp(anchor, other.anchor, t)!,
        );

  @override
  bool operator ==(Object other) =>
      other is LogoColors &&
      other.page == page &&
      other.head == head &&
      other.lines == lines &&
      other.anchor == anchor;

  @override
  int get hashCode => Object.hash(page, head, lines, anchor);
}
