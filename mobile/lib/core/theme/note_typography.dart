import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import 'app_typography.dart';
import 'tokens/anchor_tokens.dart';

/// A font of the app and its notes: one of its own, the system's, or one the
/// account has uploaded.
@immutable
class NoteFont {
  const NoteFont._(
    this.id,
    this.family,
    this.ascent,
    this.descent, {
    this.capHeight = 0.7,
    this.editorScale = 1,
    this.interfaceScale = 1,
  }) : fallback = AppTypography.sansFallback;

  /// [family] has to be loaded already.
  const NoteFont.uploaded({
    required this.id,
    required this.family,
    required this.ascent,
    required this.descent,
    required this.capHeight,
  }) : editorScale = 1,
       interfaceScale = 1,
       fallback = const [AppTypography.sans, ...AppTypography.sansFallback];

  static const sans = NoteFont._('sans', AppTypography.sans, 0.992, 0.31);
  static const serif = NoteFont._(
    'serif',
    AppTypography.noteSerif,
    1.177,
    0.308,
  );
  static const mono = NoteFont._(
    'mono',
    AppTypography.mono,
    1.02,
    0.3,
    capHeight: 0.73,
    editorScale: 0.9,
    interfaceScale: 0.9,
  );

  /// Whatever the phone draws its own text in. The numbers are Roboto's.
  static const system = NoteFont._(
    'system',
    'sans-serif',
    0.928,
    0.244,
    capHeight: 0.711,
  );

  static const values = [sans, serif, mono, system];

  static NoteFont? named(String? id) {
    for (final font in values) {
      if (font.id == id) return font;
    }
    return null;
  }

  final String id;
  final String family;
  final List<String> fallback;

  final double editorScale;

  /// Mono's letters are wide, so labels would outgrow their places.
  final double interfaceScale;

  /// Per em, from the font's hhea table.
  final double ascent;
  final double descent;

  /// Per em, from the font's OS/2 table.
  final double capHeight;

  /// From the middle of a line to the middle of its letters' ascent and
  /// descent. Flutter gives each a share of the leading as big as itself.
  double lettersMiddleOffset(double fontSize, double lineHeight) =>
      fontSize * (lineHeight / (ascent + descent) - 1) * (ascent - descent) / 2;

  /// Null for an uploaded font, which has a name of its own.
  String? labelIn(AppLocalizations l10n) => switch (id) {
    'sans' => l10n.noteFontSans,
    'serif' => l10n.noteFontSerif,
    'mono' => l10n.noteFontMono,
    'system' => l10n.noteFontSystem,
    _ => null,
  };

  @override
  bool operator ==(Object other) =>
      other is NoteFont &&
      other.id == id &&
      other.family == family &&
      other.ascent == ascent &&
      other.descent == descent &&
      other.capHeight == capHeight;

  @override
  int get hashCode => Object.hash(id, family, ascent, descent, capHeight);
}

enum NoteTextSize {
  small(0.88),
  standard(1),
  large(1.12);

  const NoteTextSize(this.scale);

  final double scale;

  String labelIn(AppLocalizations l10n) => switch (this) {
    NoteTextSize.small => l10n.textSizeSmall,
    NoteTextSize.standard => l10n.textSizeDefault,
    NoteTextSize.large => l10n.textSizeLarge,
  };
}

@immutable
class NoteTypography extends ThemeExtension<NoteTypography> {
  const NoteTypography({
    this.font = NoteFont.sans,
    this.textSize = NoteTextSize.standard,
    required this.lineHeight,
  });

  final NoteFont font;
  final NoteTextSize textSize;

  final double lineHeight;

  String get family => font.family;

  double get scale => textSize.scale * font.editorScale;

  double get bodySize => AppTypography.noteBodySize * scale;

  TextStyle get title => AppTypography.noteTitle
      .copyWith(fontFamily: family, fontFamilyFallback: font.fallback)
      .withSize(AppTypography.noteTitle.fontSize! * scale);

  TextStyle get body => AppTypography.noteBody
      .withSize(bodySize)
      .copyWith(
        fontFamily: family,
        fontFamilyFallback: font.fallback,
        height: lineHeight,
        leadingDistribution: TextLeadingDistribution.even,
      );

  TextStyle heading(int level) =>
      AppTypography.noteHeading(level, bodySize: bodySize).copyWith(
        fontFamily: family,
        fontFamilyFallback: font.fallback,
        leadingDistribution: TextLeadingDistribution.even,
      );

  TextStyle get listNumber => AppTypography.noteBody.tabular
      .withSize(bodySize * 0.9)
      .copyWith(
        fontFamily: family,
        fontFamilyFallback: font.fallback,
        fontWeight: FontWeight.w600,
        height: lineHeight,
        leadingDistribution: TextLeadingDistribution.even,
      );

  TextStyle get previewTitle => AppTypography.sheetTitle
      .withSize(AnchorTokens.typeSheetTitle.fontSize! * scale)
      .copyWith(
        fontFamily: family,
        fontFamilyFallback: font.fallback,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
      );

  TextStyle get cardTitle =>
      AppTypography.cardTitle.copyWith(fontFamily: family, fontFamilyFallback: font.fallback);

  TextStyle get cardBody => AppTypography.cardBody.copyWith(fontFamily: family, fontFamilyFallback: font.fallback);

  TextStyle get versionTitle =>
      AppTypography.noteTitle.copyWith(fontFamily: family, fontFamilyFallback: font.fallback);

  TextStyle get versionBody =>
      AppTypography.noteBody.copyWith(fontFamily: family,
        fontFamilyFallback: font.fallback, height: lineHeight);

  TextStyle versionHeading(int level) =>
      AppTypography.noteHeading(level).copyWith(fontFamily: family, fontFamilyFallback: font.fallback);

  @override
  NoteTypography copyWith({
    NoteFont? font,
    NoteTextSize? textSize,
    double? lineHeight,
  }) => NoteTypography(
    font: font ?? this.font,
    textSize: textSize ?? this.textSize,
    lineHeight: lineHeight ?? this.lineHeight,
  );

  @override
  NoteTypography lerp(NoteTypography? other, double t) {
    if (other == null) return this;
    return t < 0.5 ? this : other;
  }

  @override
  bool operator ==(Object other) =>
      other is NoteTypography &&
      other.font == font &&
      other.textSize == textSize &&
      other.lineHeight == lineHeight;

  @override
  int get hashCode => Object.hash(font, textSize, lineHeight);
}
