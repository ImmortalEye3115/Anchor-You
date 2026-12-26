import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/preferences_repository.dart';
import 'wallpaper_color.dart';

@immutable
class MaterialYouState {
  const MaterialYouState({this.wallpaper, this.isEnabled = true});

  final Color? wallpaper;
  final bool isEnabled;

  bool get isAvailable => wallpaper != null;

  /// What the theme is built from; null means Anchor's own colors.
  Color? get seed => isEnabled ? wallpaper : null;

  @override
  bool operator ==(Object other) =>
      other is MaterialYouState &&
      other.wallpaper == wallpaper &&
      other.isEnabled == isEnabled;

  @override
  int get hashCode => Object.hash(wallpaper, isEnabled);
}

/// Overridden in `main`, so the first frame already has the right colors.
final initialMaterialYouProvider = Provider<MaterialYouState>(
  (ref) => const MaterialYouState(),
);

final materialYouControllerProvider =
    NotifierProvider<MaterialYouController, MaterialYouState>(
      MaterialYouController.new,
    );

class MaterialYouController extends Notifier<MaterialYouState> {
  @override
  MaterialYouState build() => ref.watch(initialMaterialYouProvider);

  Future<void> setEnabled(bool isEnabled) async {
    state = MaterialYouState(wallpaper: state.wallpaper, isEnabled: isEnabled);
    await ref.read(preferencesRepositoryProvider).setMaterialYou(isEnabled);
  }

  /// The wallpaper may have changed while the app was in the background.
  Future<void> refresh() async {
    final wallpaper = await readWallpaperColor();
    if (!ref.mounted) return;
    state = MaterialYouState(
      wallpaper: wallpaper,
      isEnabled: state.isEnabled,
    );
  }
}

Future<MaterialYouState> loadMaterialYou(
  PreferencesRepository preferences,
) async {
  final wallpaper = await readWallpaperColor();
  if (wallpaper == null) return const MaterialYouState();
  return MaterialYouState(
    wallpaper: wallpaper,
    isEnabled: await preferences.getMaterialYou(),
  );
}
