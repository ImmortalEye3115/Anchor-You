import 'dart:math' as math;

import 'package:anchor/core/theme/app_theme.dart';
import 'package:anchor/core/theme/display_density.dart';
import 'package:anchor/core/theme/note_typography.dart';
import 'package:anchor/core/theme/tokens/anchor_tokens.dart';
import 'package:anchor/core/theme/wallpaper_colors.dart';
import 'package:anchor/features/material_you/material_you_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final first = a.computeLuminance() + 0.05;
  final second = b.computeLuminance() + 0.05;
  return math.max(first, second) / math.min(first, second);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const seeds = {
    'blue': Color(0xFF4A7BD0),
    'green': Color(0xFF5B8C5A),
    'yellow': Color(0xFFB8A030),
    'red': Color(0xFFC0504D),
    'gray': Color(0xFF777777),
  };

  for (final brightness in Brightness.values) {
    for (final MapEntry(key: name, value: seed) in seeds.entries) {
      test('$name stays readable in ${brightness.name}', () {
        final colors = wallpaperColors(seed, brightness);
        for (final (ink, fill) in [
          (colors.appText, colors.appPage),
          (colors.appText, colors.appSurface),
          (colors.appMuted, colors.appPage),
          (colors.appMuted, colors.appSubtle),
          (colors.accentInk, colors.appSurface),
          (colors.appOnInverse, colors.appInverse),
          (colors.appInverseLink, colors.appInverse),
          (colors.checkMark, colors.accentStrong),
        ]) {
          expect(_contrast(ink, fill), greaterThanOrEqualTo(4.5));
        }
        expect(
          _contrast(colors.appFieldLine, colors.appPage),
          greaterThanOrEqualTo(3),
        );
      });
    }
  }

  test('note colors people picked do not change', () {
    final colors = wallpaperColors(seeds['blue']!, Brightness.light);
    expect(colors.notes['red'], AnchorColors.light.notes['red']);
    expect(colors.tags, AnchorColors.light.tags);
    expect(colors.highlights, AnchorColors.light.highlights);
  });

  testWidgets('the theme uses the seed, and its own colors without one', (
    tester,
  ) async {
    final seeded = AppTheme.light(
      DisplayDensity.standard,
      NoteFont.sans,
      NoteTextSize.standard,
      seeds['green'],
    );
    expect(
      seeded.extension<AnchorColors>()!.accentStrong,
      isNot(AnchorColors.light.accentStrong),
    );
    expect(AppTheme.light().extension<AnchorColors>(), AnchorColors.light);
  });

  test('turning it off drops the seed', () {
    const on = MaterialYouState(wallpaper: Color(0xFF4A7BD0));
    const off = MaterialYouState(
      wallpaper: Color(0xFF4A7BD0),
      isEnabled: false,
    );
    expect(on.seed, const Color(0xFF4A7BD0));
    expect(off.seed, isNull);
    expect(off.isAvailable, isTrue);
  });
}
