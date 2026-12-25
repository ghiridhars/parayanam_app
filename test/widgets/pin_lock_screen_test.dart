// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:reader_app/screens/book_selection_screen.dart';
import 'package:reader_app/screens/pin_lock_screen.dart';
import 'package:reader_app/services/pin_auth_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> tapDigits(WidgetTester tester, String pin) async {
    for (final ch in pin.split('')) {
      final btn = find.byKey(Key('pin_key_$ch'));
      await tester.ensureVisible(btn);
      await tester.tap(btn);
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  group('PinLockScreen Widget Tests', () {
    testWidgets('gates fresh device behind Organizer Secret, then sets 4-digit PIN and unlocks app', (tester) async {
      tester.view.physicalSize = const Size(400, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = PinAuthService(
        requiredActivationHash: PinAuthService.sha256Hex('GURUVAYUR-2026'),
        useIsolate: false,
      );

      await tester.pumpWidget(
        MaterialApp(home: PinLockScreen(pinAuthService: service)),
      );
      await tester.pumpAndSettle();

      // Step 1: Activation screen blocks wrong secret
      expect(find.text('Activate Coordinator Access'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('activation_code_field')),
        'BAD-CODE',
      );
      await tester.tap(find.byKey(const Key('activate_app_button')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Invalid Organizer Secret'), findsOneWidget);

      // Valid secret advances to PIN setup
      await tester.enterText(
        find.byKey(const Key('activation_code_field')),
        'GURUVAYUR-2026',
      );
      await tester.tap(find.byKey(const Key('activate_app_button')));
      await tester.pumpAndSettle();

      expect(find.text('Create 4-Digit PIN'), findsOneWidget);

      // Step 2: Mismatched confirm PIN resets cleanly with error
      await tapDigits(tester, '1234');
      expect(find.text('Confirm 4-Digit PIN'), findsOneWidget);
      await tapDigits(tester, '5678');
      expect(find.textContaining('did not match'), findsOneWidget);
      expect(find.text('Create 4-Digit PIN'), findsOneWidget);

      // Matching PIN enters BookSelectionScreen
      await tapDigits(tester, '2580');
      await tapDigits(tester, '2580');
      expect(find.byType(BookSelectionScreen), findsOneWidget);
    });

    testWidgets('returning device unlocks with 4-digit PIN and fits 320x640 @ 1.5x without overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = PinAuthService(
        requiredActivationHash: '',
        useIsolate: false,
      );
      await service.setPin('7391');

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.5),
            ),
            child: child!,
          ),
          home: PinLockScreen(pinAuthService: service),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Enter 4-Digit PIN'), findsOneWidget);

      // Wrong PIN shows error
      await tapDigits(tester, '1111');
      expect(find.textContaining('Incorrect PIN'), findsOneWidget);

      // Correct PIN unlocks to BookSelectionScreen
      await tapDigits(tester, '7391');
      expect(find.byType(BookSelectionScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows Unable to launch app permanently after 3 wrong Organizer Secrets', (tester) async {
      tester.view.physicalSize = const Size(400, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = PinAuthService(
        requiredActivationHash: PinAuthService.sha256Hex('GURUVAYUR-2026'),
        useIsolate: false,
      );

      await tester.pumpWidget(
        MaterialApp(home: PinLockScreen(pinAuthService: service)),
      );
      await tester.pumpAndSettle();

      for (int i = 1; i <= 3; i++) {
        await tester.enterText(
          find.byKey(const Key('activation_code_field')),
          'WRONG-$i',
        );
        await tester.tap(find.byKey(const Key('activate_app_button')));
        await tester.pumpAndSettle();
      }

      expect(find.byKey(const Key('activation_blocked_banner')), findsOneWidget);
      expect(find.text('Unable to launch app'), findsOneWidget);
      expect(find.byKey(const Key('activation_code_field')), findsNothing);
      expect(find.byKey(const Key('activate_app_button')), findsNothing);

      // Re-launching PinLockScreen on the same device remains permanently blocked
      await tester.pumpWidget(
        MaterialApp(home: PinLockScreen(pinAuthService: service)),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('activation_blocked_banner')), findsOneWidget);
      expect(find.text('Unable to launch app'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders taller tablet PIN keys on 800x1280 Android tablet without overflow', (tester) async {
      tester.view.physicalSize = const Size(800, 1280);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = PinAuthService(
        requiredActivationHash: '',
        useIsolate: false,
      );
      await service.setPin('1234');

      await tester.pumpWidget(
        MaterialApp(home: PinLockScreen(pinAuthService: service)),
      );
      await tester.pumpAndSettle();

      final keySize = tester.getSize(find.byKey(const Key('pin_key_1')));
      expect(keySize.height, greaterThanOrEqualTo(64));
      expect(tester.takeException(), isNull);
    });
  });
}
