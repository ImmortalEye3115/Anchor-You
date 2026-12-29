import 'package:anchor/core/network/dio_provider.dart';
import 'package:anchor/core/session/active_user_id_provider.dart';
import 'package:anchor/features/locked_notes/notes_pin.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _User extends ActiveUserId {
  @override
  String? build() => 'u1';
}

/// Answers with what [answer] gives; null is no connection.
class _Server extends Interceptor {
  (int, Object?)? Function(RequestOptions request) answer = (_) => null;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final given = answer(options);
    if (given == null) {
      return handler.reject(DioException(requestOptions: options));
    }
    final response = Response<Object?>(
      requestOptions: options,
      statusCode: given.$1,
      data: given.$2,
    );
    if (given.$1 < 400) return handler.resolve(response);
    handler.reject(DioException(requestOptions: options, response: response));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const status = {
    'isSet': true,
    'isFallback': true,
    'wasOffered': true,
    'proof': 'password',
  };

  test('is asked for as the switch says, and always without a password', () {
    const off = PinStatus(isSet: true);
    const on = PinStatus(isSet: true, isFallback: true);
    const none = PinStatus();
    expect(fallbackWay(on, hasPassword: true), FallbackWay.pin);
    expect(fallbackWay(off, hasPassword: true), FallbackWay.password);
    expect(fallbackWay(none, hasPassword: true), FallbackWay.password);
    expect(fallbackWay(off, hasPassword: false), FallbackWay.pin);
    expect(fallbackWay(none, hasPassword: false), FallbackWay.none);
  });

  test('waits longer after each wrong one past the fourth', () {
    expect([4, 5, 6, 7, 8, 9, 50].map(secondsAfter), [
      0,
      30,
      60,
      120,
      240,
      300,
      300,
    ]);
  });

  test('says what the server says, and works without it after', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final server = _Server()..answer = (_) => (200, status);
    final container = ProviderContainer(
      overrides: [
        activeUserIdProvider.overrideWith(_User.new),
        dioProvider.overrideWithValue(Dio()..interceptors.add(server)),
      ],
    );
    addTearDown(container.dispose);
    final pin = container.read(notesPinProvider.notifier);
    await container.read(notesPinProvider.future);
    expect((await pin.fetch())?.proof, PinProof.password);

    server.answer = (_) => (403, null);
    expect((await pin.check('0000')).result, PinResult.wrong);
    server.answer = (_) => (429, {'retryAfter': 60});
    expect(await pin.check('0000'), (result: PinResult.wait, seconds: 60));
    server.answer = (_) => null;
    expect((await pin.check('1234')).result, PinResult.unknown);
    server.answer = (_) => (200, {'unlockToken': 't'});
    expect((await pin.check('1234')).result, PinResult.right);

    server.answer = (_) => null;
    var now = DateTime(2026, 12, 30);
    pin.clock = () => now;
    for (var i = 0; i < 4; i++) {
      expect((await pin.check('0000')).result, PinResult.wrong);
    }
    expect(await pin.check('0000'), (result: PinResult.wait, seconds: 30));
    expect((await pin.check('1234')).result, PinResult.wait);
    now = now.add(const Duration(seconds: 31));
    expect((await pin.check('1234')).result, PinResult.right);

    // Off again when the server can't be told.
    expect(await pin.setFallback(false), isFalse);
    expect(container.read(notesPinProvider).value?.isFallback, isTrue);

    // Removed elsewhere, so nothing is left to open notes with here.
    server.answer = (_) => (200, {'isSet': false});
    await pin.refresh();
    server.answer = (_) => null;
    expect((await pin.check('1234')).result, PinResult.unknown);
  });
}
