import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:j_fitness/main.dart' as app;

void main() {
  test('local 4 AM boundary, midnight and calendar rollover', () {
    expect(app.fitnessDay(DateTime(2027, 1, 1, 3, 59, 59)), '2026-12-31');
    expect(app.fitnessDay(DateTime(2027, 1, 1, 4)), '2027-01-01');
    expect(app.nextReset(DateTime(2027, 1, 1, 4)), DateTime(2027, 1, 2, 4));
    expect(app.routineMinute(239), 1439);
    expect(app.routineMinute(240), 0);
  });
  test('all forms and minimum rounding', () {
    expect(app.requiredTasks(19, 80), 16);
    for (int target = 1; target <= 40; target++) {
      expect(app.formIndex(0, target), 0);
      expect(app.formIndex(target, target), 8);
      for (int i = 1; i <= 8; i++) {
        final n = app.unlockAt(i, target);
        expect(app.formIndex(n, target), greaterThanOrEqualTo(i));
        expect(app.formIndex(n - 1, target), lessThan(i));
      }
    }
  });
  test('partial credit and essential gates', () {
    final list = app.defaults();
    expect(app.score(list), 0);
    expect(app.won(list), false);
    for (final t in list) {
      t['state'] = 'Done';
    }
    expect(app.score(list), 100);
    expect(app.won(list), true);
    list[3]['state'] = 'Partial';
    list[3]['actual'] = 5;
    expect(app.won(list), false);
    expect(app.score(list), 95);
    list[3]['state'] = 'Skipped';
    expect(app.won(list), false);
  });
  testWidgets('report validation and navigation', (tester) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      app.bridge,
      (c) async => c.method == 'enabled' ? true : null,
    );
    await tester.pumpWidget(
      MaterialApp(home: const app.Garden(prompts: false)),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Wake up'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wake up').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Choose the actual time.'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    for (final tab in ['Journal', 'Progress', 'Mentor', 'Profile', 'Today']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Daily minimum'), findsOneWidget);
    await tester.tap(find.byType(Slider));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Daily minimum • 100%'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Today’s transformations'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Today’s transformations'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
