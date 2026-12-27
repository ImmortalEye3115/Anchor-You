import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('anchor/app_icon');

/// Android's home screen icons; the names are those in `AppIcon.kt`.
enum AppIcon { wallpaper, blue, original }

/// Android swaps the icon once the app is left.
Future<void> useAppIcon(AppIcon icon) async {
  if (defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await _channel.invokeMethod<void>('use', icon.name);
  } on PlatformException {
    // Keeps the icon it has.
  } on MissingPluginException {
    // As above.
  }
}
