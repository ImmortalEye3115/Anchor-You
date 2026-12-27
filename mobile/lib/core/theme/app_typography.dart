import 'package:flutter/material.dart';

import 'note_typography.dart';
import 'tokens/anchor_tokens.dart';

abstract final class AppTypography {
  static const String sans = 'DM Sans';
  static const String serif = 'Playfair Display';
  static const String mono = 'JetBrains Mono';

  static const String noteSerif = 'Literata';

  /// DM Sans has no Greek or Cyrillic letters, and Playfair has no Greek.
  static const List<String> sansFallback = ['Manrope'];
  static const List<String> serifFallback = [noteSerif];

  static NoteFont _font = NoteFont.sans;
  static _InterfaceStyles _styles = _InterfaceStyles(_font);

  /// What the whole app is set in, but for the headings and code.
  static NoteFont get font => _font;

  /// The widgets on screen have to be rebuilt after it.
  static void use(NoteFont font) {
    if (font == _font) return;
    _font = font;
    _styles = _InterfaceStyles(font);
  }

  /// Per em.
  static double capHeightOf(String? family) {
    if (family == serif) return 0.708;
    if (family == _font.family) return _font.capHeight;
    for (final font in NoteFont.values) {
      if (font.family == family) return font.capHeight;
    }
    return NoteFont.sans.capHeight;
  }

  /// Playfair's default figures are old-style; `4` and `7` hang below the
  /// baseline.
  static const List<FontFeature> _liningFigures = [FontFeature.liningFigures()];

  static final TextStyle largeTitle = AnchorTokens.typeLargeTitle.copyWith(
    fontFamily: serif,
    fontFamilyFallback: serifFallback,
    fontFeatures: _liningFigures,
  );

  static TextStyle get sheetTitle => _styles.sheetTitle;

  static TextStyle get navTitle => _styles.navTitle;

  static TextStyle get row => _styles.row;

  static TextStyle get secondary => _styles.secondary;

  static TextStyle get footnote => _styles.footnote;

  /// Set in capitals by the caller.
  static TextStyle get label => _styles.label;

  static TextStyle get chip => _styles.chip;
  static TextStyle get cardTitle => _styles.cardTitle;
  static TextStyle get cardBody => _styles.cardBody;

  static TextStyle get noteTitle => _styles.noteTitle;

  /// Editor styles never inherit from the TextTheme.
  static TextStyle get noteBody => _styles.noteBody;

  static double get noteBodySize => AnchorTokens.typeBody.fontSize!;

  static TextStyle noteHeading(int level, {double? bodySize}) {
    final (scale, height, weight, tracking) = switch (level) {
      1 => (
        AnchorTokens.headingH1Scale,
        AnchorTokens.headingH1LineHeight,
        AnchorTokens.headingH1Weight,
        AnchorTokens.headingH1Tracking,
      ),
      2 => (
        AnchorTokens.headingH2Scale,
        AnchorTokens.headingH2LineHeight,
        AnchorTokens.headingH2Weight,
        AnchorTokens.headingH2Tracking,
      ),
      _ => (
        AnchorTokens.headingH3Scale,
        AnchorTokens.headingH3LineHeight,
        AnchorTokens.headingH3Weight,
        AnchorTokens.headingH3Tracking,
      ),
    };
    final size = (bodySize ?? noteBodySize) * scale;
    return TextStyle(
      fontFamily: _font.family,
      fontFamilyFallback: _font.fallback,
      height: height,
      fontWeight: weight,
      letterSpacing: tracking * size,
    ).withSize(size);
  }

  static final TextStyle code = AnchorTokens.typeCode.copyWith(
    fontFamily: mono,
  );

  static final TextStyle codeSmall = code.copyWith(
    fontSize: AnchorTokens.typeFootnote.fontSize,
  );

  static TextStyle serifText({
    double? fontSize,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
    double? height,
  }) => TextStyle(
    fontFamily: serif,
    fontFamilyFallback: serifFallback,
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    height: height,
    fontFeatures: _liningFigures,
  );

  static TextTheme textTheme(Color text, Color muted) {
    TextStyle withColor(TextStyle style, [Color? color]) =>
        style.copyWith(color: color ?? text);
    return TextTheme(
      displayLarge: withColor(largeTitle),
      displayMedium: withColor(largeTitle),
      displaySmall: withColor(largeTitle),
      headlineLarge: withColor(sheetTitle),
      headlineMedium: withColor(sheetTitle),
      headlineSmall: withColor(sheetTitle),
      titleLarge: withColor(sheetTitle),
      titleMedium: withColor(navTitle),
      titleSmall: withColor(row.copyWith(fontWeight: FontWeight.w600)),
      bodyLarge: withColor(row),
      bodyMedium: withColor(secondary),
      bodySmall: withColor(footnote, muted),
      labelLarge: withColor(secondary.copyWith(fontWeight: FontWeight.w600)),
      labelMedium: withColor(footnote),
      labelSmall: withColor(footnote, muted),
    );
  }
}

class _InterfaceStyles {
  _InterfaceStyles(this.font);

  final NoteFont font;

  TextStyle _set(TextStyle style, [double scale = 1]) => style
      .copyWith(fontFamily: font.family, fontFamilyFallback: font.fallback)
      .withSize(style.fontSize! * scale);

  TextStyle _label(TextStyle style) => _set(style, font.interfaceScale);

  late final TextStyle sheetTitle = _label(AnchorTokens.typeSheetTitle);
  late final TextStyle navTitle = _label(AnchorTokens.typeNavTitle);
  late final TextStyle row = _label(AnchorTokens.typeRow);
  late final TextStyle secondary = _label(AnchorTokens.typeUi);
  late final TextStyle footnote = _label(AnchorTokens.typeFootnote);
  late final TextStyle label = _label(AnchorTokens.typeLabel);
  late final TextStyle chip = _label(AnchorTokens.typeChip);
  late final TextStyle cardTitle = _label(AnchorTokens.typeCardTitle);
  late final TextStyle cardBody = _label(AnchorTokens.typeCardBody);
  late final TextStyle noteTitle = _set(AnchorTokens.typeNoteTitlePhone);
  late final TextStyle noteBody = _set(AnchorTokens.typeBody);
}

extension TextSize on TextStyle {
  /// [size], drawn at the font's matching optical size.
  TextStyle withSize(double size) => copyWith(
    fontSize: size,
    fontVariations: [FontVariation.opticalSize(size)],
  );
}

extension TabularFigures on TextStyle {
  TextStyle get tabular =>
      copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}
