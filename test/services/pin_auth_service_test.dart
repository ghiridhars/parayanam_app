import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:reader_app/services/pin_auth_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('PinAuthService Security Tests', () {
    test('enforces Organizer Activation Secret when hash is configured', () async {
      final expectedHash = PinAuthService.sha256Hex('SAPTAHAM-2026');
      final service = PinAuthService(requiredActivationHash: expectedHash);

      expect(service.requiresActivation, isTrue);
      expect(await service.isActivated(), isFalse);

      final wrong = await service.verifyActivationCode('WRONG-CODE');
      expect(wrong.success, isFalse);
      expect(wrong.error, contains('Invalid Organizer Secret'));
      expect(await service.isActivated(), isFalse);

      final ok = await service.verifyActivationCode('SAPTAHAM-2026');
      expect(ok.success, isTrue);
      expect(ok.error, isNull);
      expect(await service.isActivated(), isTrue);
    });

    test('sets, verifies, and changes 4-digit PIN with bcrypt hashing', () async {
      final service = PinAuthService(requiredActivationHash: '');
      expect(await service.hasPin(), isFalse);

      expect(await service.setPin('123'), isNotNull); // too short
      expect(await service.setPin('12ab'), isNotNull); // non-digits
      expect(await service.setPin('4829'), isNull);
      expect(await service.hasPin(), isTrue);

      final bad = await service.verifyPin('0000');
      expect(bad.success, isFalse);
      expect(bad.error, contains('Incorrect PIN'));

      final good = await service.verifyPin('4829');
      expect(good.success, isTrue);

      // Change PIN rejects wrong current PIN
      final badChange = await service.changePin(
        currentPin: '1111',
        newPin: '9999',
      );
      expect(badChange.success, isFalse);

      // Change PIN succeeds with right current PIN
      final okChange = await service.changePin(
        currentPin: '4829',
        newPin: '9999',
      );
      expect(okChange.success, isTrue);
      expect((await service.verifyPin('4829')).success, isFalse);
      expect((await service.verifyPin('9999')).success, isTrue);
    });

    test('bypasses Organizer Secret when activationGateEnabled is false', () async {
      final expectedHash = PinAuthService.sha256Hex('SAPTAHAM-2026');
      final service = PinAuthService(
        activationGateEnabled: false,
        requiredActivationHash: expectedHash,
      );

      expect(service.requiresActivation, isFalse);
      expect(await service.isActivated(), isTrue);
      expect(await service.isActivationBlocked(), isFalse);
    });

    test('supports plain Organizer Secret fallback for local builds', () async {
      final service = PinAuthService(
        activationGateEnabled: true,
        requiredActivationHash: '',
        requiredActivationPlain: 'LOCAL-SECRET-2026',
      );

      expect(service.requiresActivation, isTrue);
      expect(await service.isActivated(), isFalse);
      final ok = await service.verifyActivationCode('LOCAL-SECRET-2026');
      expect(ok.success, isTrue);
      expect(ok.blocked, isFalse);
      expect(await service.isActivated(), isTrue);
    });

    test('permanently blocks installation after 3 wrong Organizer Secret attempts (no cooldown timer)', () async {
      final expectedHash = PinAuthService.sha256Hex('SAPTAHAM-2026');
      final service = PinAuthService(requiredActivationHash: expectedHash);

      // Attempt 1 & 2: rejected with attempts remaining, not yet blocked
      final a1 = await service.verifyActivationCode('WRONG-1');
      expect(a1.success, isFalse);
      expect(a1.blocked, isFalse);
      expect(a1.error, contains('2 attempts left'));
      expect(await service.isActivationBlocked(), isFalse);

      final a2 = await service.verifyActivationCode('WRONG-2');
      expect(a2.success, isFalse);
      expect(a2.blocked, isFalse);
      expect(a2.error, contains('1 attempt left'));
      expect(await service.isActivationBlocked(), isFalse);

      // Attempt 3: permanently blocked
      final a3 = await service.verifyActivationCode('WRONG-3');
      expect(a3.success, isFalse);
      expect(a3.blocked, isTrue);
      expect(a3.error, contains('Unable to launch app'));
      expect(await service.isActivationBlocked(), isTrue);
      expect(await service.isActivated(), isFalse);

      // Subsequent attempt even with valid secret stays blocked
      final retry = await service.verifyActivationCode('SAPTAHAM-2026');
      expect(retry.success, isFalse);
      expect(retry.blocked, isTrue);
      expect(await service.isActivated(), isFalse);
    });

    test('daily 4-digit PIN rejects wrong PIN cleanly without exponential lockout', () async {
      final service = PinAuthService(requiredActivationHash: '');
      await service.setPin('1234');

      for (int i = 0; i < 6; i++) {
        final res = await service.verifyPin('9999');
        expect(res.success, isFalse);
        expect(res.blocked, isFalse);
        expect(res.error, 'Incorrect PIN. Please try again.');
      }

      final ok = await service.verifyPin('1234');
      expect(ok.success, isTrue);
      expect(ok.blocked, isFalse);
    });
  });
}
