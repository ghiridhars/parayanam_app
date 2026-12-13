// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_app/models/bhagavatam_schedule.dart';
import 'package:reader_app/models/reader_category.dart';
import 'package:reader_app/widgets/quick_assign_dialog.dart';

void main() {
  final categories = ReaderCategory.getDefaultCategories();
  final entry = BhagavatamSchedule.getDaySchedule(1)
      .adhyayams
      .firstWhere((e) => e.id == 's1_ch7'); // 58 lines -> Category A

  Future<QuickAssignResult?> openDialog(
    WidgetTester tester, {
    required List<ReaderCategory> dialogCategories,
    required ReaderCategory? derivedCategory,
    Size size = const Size(360, 640),
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    QuickAssignResult? captured;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                captured = await showQuickAssignDialog(
                  context,
                  entry: entry,
                  categories: dialogCategories,
                  derivedCategory: derivedCategory,
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    return captured;
  }

  group('QuickAssignDialog Widget Tests', () {
    testWidgets('pre-selects derived category and allows changing category before confirming', (tester) async {
      QuickAssignResult? result;
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  result = await showQuickAssignDialog(
                    context,
                    entry: entry,
                    categories: categories,
                    derivedCategory: categories.firstWhere((c) => c.id == 'A'),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Category A pre-selected
      expect(
        tester.widget<ChoiceChip>(find.byKey(const Key('quick_category_chip_A'))).selected,
        isTrue,
      );

      // Empty name validation
      await tester.tap(find.byKey(const Key('quick_assign_confirm_button')));
      await tester.pumpAndSettle();
      expect(find.text('Please enter reader name'), findsOneWidget);

      // Typing clears validation error
      await tester.enterText(find.byKey(const Key('quick_assign_name_field')), 'Sita');
      await tester.pumpAndSettle();
      expect(find.text('Please enter reader name'), findsNothing);

      // Switch category to B and confirm
      await tester.tap(find.byKey(const Key('quick_category_chip_B')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('quick_assign_confirm_button')));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result!.name, 'Sita');
      expect(result!.category.id, 'B');
    });

    testWidgets('falls back to first category when derivedCategory is null and submits via keyboard done', (tester) async {
      QuickAssignResult? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  result = await showQuickAssignDialog(
                    context,
                    entry: entry,
                    categories: categories,
                    derivedCategory: null,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(
        tester.widget<ChoiceChip>(find.byKey(const Key('quick_category_chip_A'))).selected,
        isTrue,
      );

      await tester.enterText(find.byKey(const Key('quick_assign_name_field')), 'Lakshmi');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result!.name, 'Lakshmi');
      expect(result!.category.id, 'A');
    });

    testWidgets('returns null safely when categories list is empty', (tester) async {
      final result = await openDialog(
        tester,
        dialogCategories: const [],
        derivedCategory: null,
      );
      expect(result, isNull);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('renders without overflow on 320x640 at 1.5x text scale', (tester) async {
      await openDialog(
        tester,
        dialogCategories: categories,
        derivedCategory: categories.first,
        size: const Size(320, 640),
        textScale: 1.5,
      );
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
