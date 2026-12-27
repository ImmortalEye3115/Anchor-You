import 'dart:convert';
import 'dart:io';

import 'package:anchor/core/storage/preferences_repository.dart';
import 'package:anchor/core/theme/app_theme.dart';
import 'package:anchor/core/theme/app_typography.dart';
import 'package:anchor/core/theme/display_density.dart';
import 'package:anchor/core/theme/logo_colors.dart';
import 'package:anchor/core/theme/note_typography.dart';
import 'package:anchor/features/look/font_metrics.dart';
import 'package:anchor/features/look/look.dart';
import 'package:anchor/features/look/look_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a typed color is read as hex or as RGB', () {
    for (final (typed, theme) in [
      ('#374A8B', '#374A8B'),
      ('374a8b', '#374A8B'),
      ('#38b', '#3388BB'),
      ('rgb(55, 74, 139)', '#374A8B'),
      (' 55 74 139 ', '#374A8B'),
      ('256, 0, 0', null),
      ('#12345', null),
      ('', null),
    ]) {
      expect(parseTheme(typed), theme, reason: typed);
    }
    expect(seedOf('#374A8B'), LogoColors.blueSeed);
    expect(seedOf(originalTheme), isNull);
  });

  group('defaults and picks', () {
    const inter = UploadedFont(
      id: 'f1',
      name: 'Inter',
      files: [FontFile('a')],
    );

    test('a pick counts until the account gets another default', () {
      const picked = LookState(
        defaults: LookDefaults(theme: '#386A20', themeRevision: 3),
        themePick: LookPick('#B3261E', 3),
        fontPick: LookPick('serif', 0),
      );
      expect(picked.theme, '#B3261E');
      expect(picked.font, NoteFont.serif);

      final changed = picked.copyWith(
        defaults: const LookDefaults(
          theme: '#006A6A',
          themeRevision: 4,
          font: 'mono',
          fontRevision: 1,
        ),
      );
      expect(changed.theme, '#006A6A');
      expect(changed.font, NoteFont.mono);

      // An undo sets the old revision again.
      expect(changed.copyWith(defaults: picked.defaults).theme, '#B3261E');
    });

    test('without any, it is Blue and Sans', () {
      expect(const LookState().theme, blueTheme);
      expect(const LookState().font, NoteFont.sans);
    });

    test('a deleted font gives way to the default', () {
      const look = LookState(
        defaults: LookDefaults(font: 'serif'),
        fontPick: LookPick('f1', 0),
        uploads: [inter],
      );
      expect(look.fontId, 'f1');
      expect(look.font, NoteFont.sans, reason: 'not on the phone yet');
      expect(look.copyWith(uploads: const []).fontId, 'serif');
    });

    test('are the same after they were saved', () {
      const look = LookState(
        userId: 'u1',
        defaults: LookDefaults(theme: originalTheme, themeRevision: 2),
        fontPick: LookPick('f1', 0),
        uploads: [inter],
      );
      final read = LookState.fromJson(
        jsonDecode(jsonEncode(look)) as Map<String, dynamic>,
      );
      expect(jsonEncode(read), jsonEncode(look));
      expect(read.theme, originalTheme);
    });

    test('a font whose id could leave its folder is not taken', () {
      expect(
        UploadedFont.fromJson({
          'id': '../x',
          'name': 'X',
          'files': [
            {'id': 'a'},
          ],
        }),
        isNull,
      );
    });
  });

  test('the font a phone had before defaults is still its own', () async {
    FlutterSecureStorage.setMockInitialValues({'editor_note_face': 'mono'});
    const preferences = PreferencesRepository(FlutterSecureStorage());
    final look = await loadLook(preferences);
    expect(look.font, NoteFont.mono);
    expect(look.defaultFontId, 'sans');
  });

  test('a font file\'s own numbers are read, and other files are not', () {
    final metrics = readFontMetrics(
      File('assets/fonts/JetBrainsMono-Regular.ttf').readAsBytesSync(),
    )!;
    expect(metrics.ascent, NoteFont.mono.ascent);
    expect(metrics.descent, NoteFont.mono.descent);
    expect(metrics.capHeight, closeTo(NoteFont.mono.capHeight, 0.001));
    expect(readFontMetrics(utf8.encode('not a font at all')), isNull);
    expect(readFontMetrics(utf8.encode('')), isNull);
  });

  test('the font sets the whole app, but not the headings and code', () {
    addTearDown(() => AppTypography.use(NoteFont.sans));
    AppTypography.use(NoteFont.serif);
    for (final style in [
      AppTypography.row,
      AppTypography.label,
      AppTypography.cardTitle,
      AppTypography.sheetTitle,
      AppTypography.noteHeading(1),
    ]) {
      expect(style.fontFamily, AppTypography.noteSerif);
    }
    expect(AppTypography.largeTitle.fontFamily, AppTypography.serif);
    expect(AppTypography.code.fontFamily, AppTypography.mono);
  });

  test('the logo has the icon\'s blue, and the original has none', () {
    LogoColors? logoOf(Color? seed) => AppTheme.light(
      DisplayDensity.standard,
      NoteFont.sans,
      NoteTextSize.standard,
      seed,
    ).extension<LogoColors>();
    expect(logoOf(LogoColors.blueSeed)!.page, const Color(0xFFBCCBFF));
    expect(logoOf(null), isNull);
    final green = logoOf(seedOf('#386A20'))!;
    expect(green.page.g, greaterThan(green.page.b));
    expect(
      green.page.computeLuminance(),
      greaterThan(green.head.computeLuminance()),
    );
  });
}
