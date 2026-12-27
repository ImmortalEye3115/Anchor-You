import 'dart:typed_data';

import 'package:anchor/features/notes/data/waveform.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const channel = MethodChannel('anchor/waveform');

  Future<List<double>?> read() {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.listen(waveformProvider('/a.m4a'), (_, _) {});
    return container.read(waveformProvider('/a.m4a').future);
  }

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('the loudest part fills the height', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect((call.arguments as Map)['path'], '/a.m4a');
      return Float64List.fromList([0.1, 0.5, 0.25]);
    });
    expect(await read(), [0.2, 1.0, 0.5]);
  });

  test('a file the phone can’t read has no waveform', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(code: 'unreadable'),
    );
    expect(await read(), isNull);
  });

  test('silence stays flat', () {
    expect(normalizePeaks([0, 0, 0]), [0, 0, 0]);
  });

  test('peaks fit any number of bars and keep the loudest', () {
    expect(fitPeaks([0.1, 0.9, 0.2, 0.3], 2), [0.9, 0.3]);
    expect(fitPeaks([0.1, 0.9], 4), [0.1, 0.1, 0.9, 0.9]);
    expect(fitPeaks([0.5], 0), isEmpty);
  });
}
