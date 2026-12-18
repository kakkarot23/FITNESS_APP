import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:j_fitness/main.dart' as app;

void main() {
  test('Excel restores reports, notes and settings', () {
    final list = app.defaults();
    list.first['state'] = 'Done';
    final raw = jsonEncode({
      'plan': app.defaults(),
      'days': {
        '2026-01-01': {'tasks': list, 'Reflection': 'Kind & calm <3'},
        '2026-01-02': {'tasks': app.defaults()},
      },
      'alerts': false,
      'minimum': 75,
      'notes': {'Book library': 'A & B'},
      'email': 'example@example.com',
    });
    final bytes = app.workbook(raw);
    expect(jsonEncode(app.decodeBook(bytes)), raw);
    File('build/check.xlsx').writeAsBytesSync(bytes);
  });
  testWidgets('login, chart controls and profile backups', (t) async {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(
      app.bridge,
      (c) async => c.method == 'login'
          ? c.arguments == 'fixture'
          : c.method == 'enabled'
          ? true
          : null,
    );
    await t.pumpWidget(const MaterialApp(home: app.Login()));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, 'fixture');
    await t.tap(find.text('Sign in'));
    await t.pumpAndSettle();
    if (find.text('Close').evaluate().isNotEmpty) {
      await t.tap(find.text('Close'));
      await t.pumpAndSettle();
    }
    await t.tap(find.text('Progress'));
    await t.pumpAndSettle();
    for (final s in ['Pie', 'Bar', 'Trend']) {
      await t.ensureVisible(find.text(s));
      await t.pumpAndSettle();
      await t.tap(find.text(s));
      await t.pumpAndSettle();
    }
    await t.tap(find.text('Profile'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('Back up'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Restore'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
