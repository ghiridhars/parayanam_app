// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_app/models/bhagavatam_schedule.dart';
import 'package:reader_app/models/reader_category.dart';
import 'package:reader_app/models/waitlist_entry.dart';
import 'package:reader_app/widgets/mahatmyam_bulk_assign_form.dart';
import 'package:reader_app/widgets/waitlist_panel.dart';

void main() {
  final categories = ReaderCategory.getDefaultCategories();

  group('Waitlist & Mahatmyam Bulk Assign Widget Tests', () {
    testWidgets('showAddToWaitlistDialog supports name-only entry and optional preferred category', (tester) async {
      AddWaitlistResult? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  result = await showAddToWaitlistDialog(
                    context,
                    categories: categories,
                  );
                },
                child: const Text('Open Waitlist Dialog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Waitlist Dialog'));
      await tester.pumpAndSettle();

      // Reject empty name
      await tester.tap(find.byKey(const Key('waitlist_confirm_button')));
      await tester.pumpAndSettle();
      expect(find.text('Please enter reader name'), findsOneWidget);

      // Enter name only (preferredCategory defaults to Any -> null)
      await tester.enterText(
        find.byKey(const Key('waitlist_name_field')),
        'Radha Krishna',
      );
      await tester.tap(find.byKey(const Key('waitlist_confirm_button')));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result!.name, 'Radha Krishna');
      expect(result!.preferredCategoryId, isNull);
    });

    testWidgets('WaitlistListView renders queued readers and triggers Assign/Remove callbacks', (tester) async {
      WaitlistEntry? promoted;
      WaitlistEntry? removed;
      final entries = [
        WaitlistEntry(
          id: 'w1',
          name: 'Lakshmi',
          dayNumber: 1,
          preferredCategoryId: 'C',
          addedAt: DateTime(2026, 12, 11, 8, 15),
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: WaitlistListView(
                entries: entries,
                hasOpenAdhyayams: true,
                isReadOnly: false,
                onAddToWaitlist: () {},
                onPromote: (e) => promoted = e,
                onRemove: (e) => removed = e,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Lakshmi'), findsOneWidget);
      expect(find.text('Prefers C'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('promote_btn_w1')));
      await tester.pumpAndSettle();
      expect(promoted?.id, 'w1');

      await tester.tap(find.byTooltip('Remove from waitlist'));
      await tester.pumpAndSettle();
      expect(removed?.id, 'w1');
    });

    testWidgets('MahatmyamBulkAssignForm assigns multiple checked Adhyayams to one reader', (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final mahatmyamEntries = BhagavatamSchedule.getDaySchedule(
        0,
        includeMahatmyam: true,
        separateMahatmyamDay: true,
      ).adhyayams;

      String? submittedName;
      List<AdhyayamEntry> submittedEntries = [];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: MahatmyamBulkAssignForm(
                categories: categories,
                unassigned: mahatmyamEntries,
                onSubmit: (name, category, entries) async {
                  submittedName = name;
                  submittedEntries = entries;
                  return null;
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('bulk_assign_name_field')),
        'Subramanian',
      );
      // Ch 1 is pre-selected; also check Ch 2 and Ch 3
      await tester.tap(find.byKey(const ValueKey('bulk_form_check_mahatmyam_2')));
      await tester.tap(find.byKey(const ValueKey('bulk_form_check_mahatmyam_3')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Selected: 3 Adhyayams • 230 slokas total'), findsOneWidget);

      final submitBtn = find.byKey(const Key('bulk_assign_submit_button'));
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(submittedName, 'Subramanian');
      expect(submittedEntries.map((e) => e.id).toList(), [
        'mahatmyam_1',
        'mahatmyam_2',
        'mahatmyam_3',
      ]);
    });
  });
}
