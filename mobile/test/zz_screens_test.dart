// ignore_for_file: type=lint, unused_import, unused_element, unused_local_variable, avoid_dynamic_calls, directives_ordering
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:anchor/core/network/connectivity_provider.dart';
import 'package:anchor/core/network/server_config_provider.dart';
import 'package:anchor/core/storage/preferences_repository.dart';
import 'package:anchor/core/theme/app_theme.dart';
import 'package:anchor/core/theme/app_typography.dart';
import 'package:anchor/core/theme/display_density.dart';
import 'package:anchor/core/theme/note_typography.dart';
import 'package:anchor/core/widgets/anchor_logo.dart';
import 'package:anchor/core/widgets/segmented_control.dart';
import 'package:anchor/features/auth/domain/oidc_config.dart';
import 'package:anchor/features/auth/domain/user.dart';
import 'package:anchor/features/auth/presentation/auth_controller.dart';
import 'package:anchor/features/auth/presentation/oidc_config_provider.dart';
import 'package:anchor/features/look/look_controller.dart';
import 'package:anchor/features/material_you/material_you_controller.dart';
import 'package:anchor/features/server/data/server_info_provider.dart';
import 'package:anchor/features/settings/presentation/editor_preferences_controller.dart';
import 'package:anchor/features/settings/presentation/settings_screen.dart';
import 'package:anchor/features/sync/data/sync_compatibility.dart';
import 'package:anchor/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

class _SignedOut extends AuthController {
  @override
  Future<User?> build() async => null;
}

class _App extends ConsumerWidget {
  const _App({required this.isMotionReduced});

  final bool isMotionReduced;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      theme: AppTheme.light(
        DisplayDensity.standard,
        ref.watch(lookControllerProvider).font,
        ref.watch(editorPreferencesControllerProvider).noteTextSize,
        ref.watch(themeSeedProvider),
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(disableAnimations: isMotionReduced),
        child: child!,
      ),
      home: const SettingsScreen(),
    );
  }
}

final _english = lookupAppLocalizations(const Locale('en'));


void main() {
  testWidgets('screens', (tester) async {
    final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final f in manifest) {
      final loader = FontLoader(f['family'] as String);
      for (final a in f['fonts'] as List) {
        loader.addFont(rootBundle.load(a['asset'] as String));
      }
      await loader.load();
    }
    FlutterSecureStorage.setMockInitialValues({});
    PackageInfo.setMockInitialValues(appName: 'A', packageName: 'a', version: '1.0.0', buildNumber: '1', buildSignature: '');
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(overrides: [
      isOnlineProvider.overrideWithValue(true),
      serverUrlProvider.overrideWithValue('https://example.test'),
      authControllerProvider.overrideWith(_SignedOut.new),
      oidcConfigProvider.overrideWith((ref) async => const OidcConfig()),
      serverInfoProvider.overrideWith((ref) async => null),
      syncCompatibilityProvider.overrideWith((ref) async => SyncCompatibility.ok),
      initialMaterialYouProvider.overrideWithValue(const MaterialYouState(wallpaper: Color(0xFF6A8F5B), isEnabled: false)),
    ]);
    addTearDown(container.dispose);
    const key = ValueKey('shot');
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const RepaintBoundary(key: key, child: _App(isMotionReduced: true))));
    await tester.pumpAndSettle();
    Future<void> shot(String name) async {
      final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
      final data = (await tester.runAsync(() async => (await b.toImage(pixelRatio: 1.4)).toByteData(format: ui.ImageByteFormat.png)))!;
      final text = base64Encode(data.buffer.asUint8List());
      for (var i = 0; i < text.length; i += 3000) {
        // ignore: avoid_print
        print('SHOT $name ${text.substring(i, i + 3000 > text.length ? text.length : i + 3000)}');
      }
    }
    await shot('a');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -620));
    await tester.pumpAndSettle();
    await shot('b');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -5000));
    await tester.pumpAndSettle();
    await shot('c');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 9000));
    await tester.pumpAndSettle();
    await Scrollable.ensureVisible(tester.element(find.bySemanticsLabel('Custom color')), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Custom color'));
    await tester.pumpAndSettle();
    await shot('d');
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    AppTypography.use(NoteFont.mono);
    await container.read(lookControllerProvider.notifier).pickFont('mono');
    await container.read(lookControllerProvider.notifier).pickTheme('#386A20');
    await tester.pumpAndSettle();
    await shot('e');
    AppTypography.use(NoteFont.sans);
  });
}
