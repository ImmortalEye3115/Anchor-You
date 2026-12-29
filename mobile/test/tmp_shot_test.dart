// ignore_for_file: avoid_print, directives_ordering
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:anchor/core/theme/app_theme.dart';
import 'package:anchor/core/network/connectivity_provider.dart';
import 'package:anchor/core/network/server_config_provider.dart';
import 'package:anchor/core/session/active_user_id_provider.dart';
import 'package:anchor/features/auth/domain/oidc_config.dart';
import 'package:anchor/features/auth/domain/user.dart';
import 'package:anchor/features/auth/presentation/auth_controller.dart';
import 'package:anchor/features/auth/presentation/oidc_config_provider.dart';
import 'package:anchor/features/locked_notes/locked_notes.dart';
import 'package:anchor/features/locked_notes/notes_pin.dart';
import 'package:anchor/features/locked_notes/pin_sheet.dart';
import 'package:anchor/features/server/data/server_info_provider.dart';
import 'package:anchor/features/settings/presentation/settings_screen.dart';
import 'package:anchor/features/sync/data/sync_compatibility.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:anchor/features/locked_notes/lock_preferences.dart';
import 'package:anchor/features/locked_notes/password_sheet.dart';
import 'package:anchor/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Pin extends NotesPin {
  @override
  Future<PinStatus> build() async => const PinStatus(isSet: true, isFallback: true, proof: PinProof.password);
  @override
  Future<bool> refresh() async => true;
  @override
  Future<PinAnswer> check(String pin) async => (result: PinResult.wrong, seconds: 0);
}

class _Defaults extends LockDefaults {
  @override
  Future<LockOptions> build() async => const LockOptions();
  @override
  Future<void> refresh() async {}
}

class _Out extends AuthController {
  @override
  Future<User?> build() async => null;
}

class _NoUser extends ActiveUserId {
  @override
  String? build() => null;
}

class _After extends LockAfter {
  @override
  Duration build() => const Duration(minutes: 10);
}

void main() {
  testWidgets('password window', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    PackageInfo.setMockInitialValues(appName: 'Anchor', packageName: 'a', version: '1.0.0', buildNumber: '1', buildSignature: '');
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
          notesPinProvider.overrideWith(_Pin.new),
          lockDefaultsProvider.overrideWith(_Defaults.new),
          authControllerProvider.overrideWith(_Out.new),
          activeUserIdProvider.overrideWith(_NoUser.new),
          isOnlineProvider.overrideWithValue(true),
          serverUrlProvider.overrideWithValue('https://example.test'),
          oidcConfigProvider.overrideWith((ref) async => const OidcConfig()),
          serverInfoProvider.overrideWith((ref) async => null),
          syncCompatibilityProvider.overrideWith((ref) async => SyncCompatibility.ok),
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
    askForSecret(
      page,
      title: 'Unlock note',
      confirmLabel: 'Unlock',
      isPin: true,
      hasPassword: true,
      isUnlock: true,
    ).ignore();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '1111');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await shot('a');
    Navigator.of(page).pop();
    await tester.pumpAndSettle();
    showPinSheet(page, PinTask.change, PinProof.password).ignore();
    await tester.pumpAndSettle();
    await shot('b');
    Navigator.of(page).pop();
    await tester.pumpAndSettle();
    showPinSheet(page, PinTask.remove, PinProof.password).ignore();
    await tester.pumpAndSettle();
    await shot('c');
    Navigator.of(page).pop();
    await tester.pumpAndSettle();
    Navigator.of(page).push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen(showsLocks: true))).ignore();
    await tester.pumpAndSettle();
    await shot('d');
  });
}
