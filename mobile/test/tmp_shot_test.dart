// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:anchor/core/theme/app_theme.dart';
import 'package:anchor/features/locked_notes/account_password.dart';
import 'package:anchor/features/locked_notes/lock_preferences.dart';
import 'package:anchor/features/locked_notes/password_sheet.dart';
import 'package:anchor/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Wrong implements AccountPassword {
  @override
  Future<PasswordAnswer> check(String password) async => PasswordAnswer.wrong;
}

class _After extends LockAfter {
  @override
  Duration build() => const Duration(minutes: 10);
}

void main() {
  testWidgets('password window', (tester) async {
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final f in manifest) {
      final loader = FontLoader(f['family'] as String);
      for (final a in f['fonts'] as List) {
        loader.addFont(rootBundle.load(a['asset'] as String));
      }
      await loader.load();
    }
    tester.view.physicalSize = const Size(780, 1500);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    const key = ValueKey('shot');
    Future<void> shot(String name) async {
      final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
      final data = (await tester.runAsync(
        () async => (await box.toImage(
          pixelRatio: 1.3,
        )).toByteData(format: ui.ImageByteFormat.png),
      ))!;
      final text = base64Encode(data.buffer.asUint8List());
      for (var i = 0; i < text.length; i += 3000) {
        print(
          'SHOT $name ${text.substring(i, i + 3000 > text.length ? text.length : i + 3000)}',
        );
      }
    }

    late BuildContext page;
    Widget app(ThemeData theme) => RepaintBoundary(
      key: key,
      child: ProviderScope(
        overrides: [
          accountPasswordProvider.overrideWithValue(_Wrong()),
          lockAfterProvider.overrideWith(_After.new),
        ],
        child: MaterialApp(
          theme: theme,
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) {
                page = context;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(app(AppTheme.dark()));
    askForPassword(
      page,
      title: 'Unlock note',
      confirmLabel: 'Unlock',
      isUnlock: true,
    ).ignore();
    await tester.pumpAndSettle();
    await shot('a');
    await tester.enterText(find.byType(TextField), 'x');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await shot('b');
  });
}
