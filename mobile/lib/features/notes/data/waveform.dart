import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _channel = MethodChannel('anchor/waveform');

/// More than fit across a phone; [fitPeaks] brings them down.
const _measured = 400;

/// How loud each part of a sound file is, from 0 to 1; null when the phone
/// can't read it.
final waveformProvider = FutureProvider.autoDispose
    .family<List<double>?, String>((ref, file) async {
      try {
        final peaks = await _channel.invokeListMethod<double>('peaks', {
          'path': file,
          'count': _measured,
        });
        return peaks == null ? null : normalizePeaks(peaks);
      } on PlatformException {
        return null;
      } on MissingPluginException {
        return null;
      }
    });

/// The loudest becomes 1; silence stays flat.
List<double> normalizePeaks(List<double> peaks) {
  final loudest = peaks.fold(0.0, math.max);
  if (loudest < 0.001) return peaks;
  return [for (final peak in peaks) peak / loudest];
}

/// The same shape in [count] bars.
List<double> fitPeaks(List<double> peaks, int count) {
  if (count <= 0 || peaks.isEmpty) return const [];
  return [
    for (var i = 0; i < count; i++)
      peaks
          .sublist(
            i * peaks.length ~/ count,
            math.max(
              i * peaks.length ~/ count + 1,
              (i + 1) * peaks.length ~/ count,
            ),
          )
          .fold(0.0, math.max),
  ];
}
