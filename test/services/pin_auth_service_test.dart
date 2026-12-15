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

    test('applies exponential brute-force cooldown after 5 consecutive failures', () async {
      var now = DateTime(2026, 12, 15, 8, 0, 0);
      final service = PinAuthService(
        requiredActivationHash: '',
        clock: () => now,
      );
      await service.setPin('1234');

      // 4 failures: no lockout yet
      for (int i = 0; i < 4; i++) {
        final res = await service.verifyPin('9999');
        expect(res.success, isFalse);
        expect(res.lockout, isNull);
      }

      // 5th failure triggers 30s lockout
      final fifth = await service.verifyPin('9999');
      expect(fifth.success, isFalse);
      expect(fifth.lockout, const Duration(seconds: 30));

      // Even correct PIN is rejected while locked out
      final blocked = await service.verifyPin('1234');
      expect(blocked.success, isFalse);
      expect(blocked.error, contains('Locked out'));

      // Advance clock past 30s -> valid PIN succeeds and resets failure count
      now = now.add(const Duration(seconds: 31));
      final unlocked = await service.verifyPin('1234');
      expect(unlocked.success, isTrue);
      expect(await service.remainingLockout(), isNull);
    });
  });
}
