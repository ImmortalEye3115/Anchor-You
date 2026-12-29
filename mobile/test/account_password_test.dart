import 'package:anchor/features/auth/data/remote/auth_service.dart';
import 'package:anchor/features/auth/domain/auth_failure.dart';
import 'package:anchor/features/locked_notes/account_password.dart';
import 'package:anchor/features/locked_notes/saved_secret.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuth extends Mock implements AuthService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('stretches a password as PBKDF2 does', () {
    final hash = stretchPassword('password', 'salt'.codeUnits, rounds: 2);
    expect(
      [for (final byte in hash) byte.toRadixString(16).padLeft(2, '0')].join(),
      'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43',
    );
  });

  test('opens without a connection once the server said yes', () async {
    FlutterSecureStorage.setMockInitialValues({});
    const storage = FlutterSecureStorage();
    final auth = _MockAuth();
    final password = AccountPassword(auth, storage, 'u1');
    void isOffline() => when(
      () => auth.verifyPassword(any()),
    ).thenThrow(const UnreachableFailure());

    isOffline();
    expect(await password.check('right'), PasswordAnswer.unknown);

    when(
      () => auth.verifyPassword(any()),
    ).thenAnswer((call) async => call.positionalArguments.single == 'right');
    expect(await password.check('nope'), PasswordAnswer.wrong);
    expect(await password.check('right'), PasswordAnswer.right);

    isOffline();
    expect(await password.check('right'), PasswordAnswer.right);
    expect(await password.check('nope'), PasswordAnswer.wrong);
    expect(
      await AccountPassword(auth, storage, 'u2').check('right'),
      PasswordAnswer.unknown,
    );
  });
}
