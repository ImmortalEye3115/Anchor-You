import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

const _channel = MethodChannel('anchor/wallpaper_color');

/// The wallpaper's accent color, or null where the system has none.
Future<Color?> readWallpaperColor() async {
  if (defaultTargetPlatform != TargetPlatform.android) return null;
  try {
    final value = await _channel.invokeMethod<int>('accent');
    return value == null ? null : Color(value);
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}
