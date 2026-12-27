import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'app/app_bootstrap.dart';
import 'app/bootstrap.dart';
import 'app/router/app_router.dart';
import 'core/motion/springs.dart';
import 'core/storage/preferences_repository.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_typography.dart';
import 'features/home_widget/data/home_widget_service.dart';
import 'features/locked_notes/lock_watcher.dart';
import 'features/look/look_controller.dart';
import 'features/material_you/material_you_controller.dart';
import 'features/reminders/data/reminder_scheduler.dart';
import 'features/reminders/presentation/reminder_tap_handler.dart';
import 'features/settings/presentation/editor_preferences_controller.dart';
import 'features/settings/presentation/theme_preferences_controller.dart';
import 'features/share_target/data/share_target_service.dart';
import 'features/share_target/presentation/share_sheet_app.dart';
import 'features/sync/data/sync_manager.dart';
import 'l10n/l10n.dart';

void main() async {
  final bootstrap = await initializeApp();
  const preferences = PreferencesRepository(FlutterSecureStorage());
  final materialYou = await loadMaterialYou(preferences);
  final look = await loadLook(preferences);
  runApp(
    ProviderScope(
      overrides: [
        appBootstrapProvider.overrideWithValue(bootstrap),
        initialMaterialYouProvider.overrideWithValue(materialYou),
        initialLookProvider.overrideWithValue(look),
      ],
      child: const AnchorApp(),
    ),
  );
}

/// The sheet Android shows when another app shares to Anchor.
@pragma('vm:entry-point')
Future<void> shareMain() => runShareSheet();

class AnchorApp extends ConsumerStatefulWidget {
  const AnchorApp({super.key});

  @override
  ConsumerState<AnchorApp> createState() => _AnchorAppState();
}

class _AnchorAppState extends ConsumerState<AnchorApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    unawaited(ref.read(materialYouControllerProvider.notifier).refresh());
    unawaited(ref.read(lookControllerProvider.notifier).refresh());
  }

  /// Widgets that read their text styles without the theme have no other way
  /// to hear of a new font.
  void _rebuildAll() {
    if (!mounted) return;
    void rebuild(Element element) {
      element
        ..markNeedsBuild()
        ..visitChildren(rebuild);
    }

    (context as Element).visitChildren(rebuild);
  }

  @override
  void didChangeAccessibilityFeatures() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(goRouterProvider);
    final themeMode = ref.watch(themeModeControllerProvider);
    final density = ref.watch(displayDensityControllerProvider);
    final seed = ref.watch(themeSeedProvider);
    final font = ref.watch(
      lookControllerProvider.select((look) => look.font),
    );
    final textSize = ref.watch(
      editorPreferencesControllerProvider.select(
        (editor) => editor.noteTextSize,
      ),
    );
    if (font != AppTypography.font) {
      AppTypography.use(font);
      WidgetsBinding.instance.addPostFrameCallback((_) => _rebuildAll());
    }

    ref.watch(syncManagerProvider);
    ref.watch(homeWidgetSyncProvider);
    ref.watch(homeWidgetLaunchHandlerProvider);
    ref.watch(reminderSchedulerProvider);
    ref.watch(reminderTapHandlerProvider);
    ref.watch(shareImportProvider);
    ref.watch(shareContextSyncProvider);

    return MaterialApp.router(
      onGenerateTitle: (context) => context.l10n.appName,
      theme: AppTheme.light(density, font, textSize, seed),
      darkTheme: AppTheme.dark(density, font, textSize, seed),
      themeMode: themeMode,
      themeAnimationStyle: isSystemMotionReduced
          ? AnimationStyle.noAnimation
          : null,
      routerConfig: router,
      builder: (context, child) => BackdropGroup(child: LockWatcher(child: child!)),
      localizationsDelegates: const [
        ...AppLocalizations.localizationsDelegates,
        FlutterQuillLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      localeListResolutionCallback: appLocaleFor,
    );
  }
}
