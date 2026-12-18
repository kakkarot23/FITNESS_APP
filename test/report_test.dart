import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:j_fitness/main.dart' as app;

void main() {
  testWidgets('save water, reopen database, update total', (t) async {
    String? raw;
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(app.bridge, (c) async {
      if (c.method == 'load') return raw;
      if (c.method == 'save') raw = c.arguments as String;
      if (c.method == 'enabled') return true;
      return null;
    });
    for (final total in [250, 2500]) {
      await t.pumpWidget(const MaterialApp(home: app.Garden(prompts: false)));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('Water intake'),
        125,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Water intake'));
      await t.pumpAndSettle();
      if (total == 2500)
        expect(
          t.widget<TextField>(find.byType(TextField).first).controller!.text,
          '250',
        );
      await t.enterText(find.byType(TextField).first, '$total');
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      final water = jsonDecode(raw!)['days'].values.last['tasks'][1];
      expect(water['actual'], total);
      expect(water['state'], total == 250 ? 'Partial' : 'Done');
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    }
  });
}
