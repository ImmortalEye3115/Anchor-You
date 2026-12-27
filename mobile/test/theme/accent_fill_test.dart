import 'package:anchor/core/theme/app_theme.dart';
import 'package:anchor/core/theme/context_extensions.dart';
import 'package:anchor/core/theme/display_density.dart';
import 'package:anchor/core/theme/note_typography.dart';
import 'package:anchor/core/theme/tokens/anchor_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('bars and fills are orange until a theme color is chosen', (
    tester,
  ) async {
    Future<BuildContext> pump(ThemeData theme) async {
      late BuildContext found;
      await tester.pumpWidget(
        Theme(
          data: theme,
          child: Builder(
            builder: (context) {
              found = context;
              return const SizedBox();
            },
          ),
        ),
      );
      return found;
    }

    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      final context = await pump(theme);
      expect(context.accentFill, AnchorTokens.colorAccentFill);
    }
    final context = await pump(
      AppTheme.dark(
        DisplayDensity.standard,
        NoteFont.sans,
        NoteTextSize.standard,
        Colors.indigo,
      ),
    );
    expect(context.accentFill, context.anchor.accentStrong);
    expect(context.accentFill, isNot(AnchorTokens.colorAccentFill));
  });
}
