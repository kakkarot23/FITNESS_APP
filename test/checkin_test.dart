import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:j_fitness/main.dart' as app;

void main() {
  test('due order, 4am rollover, snooze and completed filtering', () {
    final now = DateTime(2026, 1, 2, 1);
    final rows = [
      {'id': 'wake', 'time': 330},
      {'id': 'today', 'time': 20},
      {'id': 'later', 'time': 120},
      {'id': 'done', 'time': 15, 'state': 'Done'},
      {
        'id': 'snooze',
        'time': 17,
        'state': 'Postponed',
        'later': now.millisecondsSinceEpoch + 1,
      },
    ];
    expect(app.dueTasks(rows, now).map((t) => t['id']), ['today', 'wake']);
    expect(
      app.dueTasks(rows, now.add(const Duration(seconds: 1))).first['id'],
      'snooze',
    );
  });
  for (final action in [
    'Yes',
    'No',
    'later',
    'notification',
    'failure',
    'session',
  ]) {
    testWidgets('due report $action', (t) async {
      final today = app.fitnessDay(DateTime.now());
      final task = app.defaults()[2];
      task['time'] = 240;
      final plan = [task];
      String raw = jsonEncode({
        'days': {},
        'plan': plan,
        'notes': {},
        'alerts': true,
      });
      bool signed = true;
      bool sent = false;
      bool fail = false;
      String? alarms;
      final m =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      m.setMockMethodCallHandler(app.bridge, (c) async {
        switch (c.method) {
          case 'load':
            return raw;
          case 'session':
            return signed;
          case 'logout':
            signed = false;
            return true;
          case 'enabled':
            return true;
          case 'schedule':
            alarms = c.arguments as String;
            return null;
          case 'save':
            if (fail) throw PlatformException(code: 'disk');
            raw = c.arguments as String;
            return true;
          case 'open':
            if (action == 'notification' && !sent) {
              sent = true;
              return {'id': task['id'], 'day': today, 'action': 'no'};
            }
        }
        return null;
      });
      await t.pumpWidget(const MaterialApp(home: app.Login()));
      await t.pumpAndSettle();
      expect(find.text('Sign in'), findsNothing);
      if (action == 'session') {
        await t.tap(find.text('Close'));
        await t.pumpAndSettle();
        await t.tap(find.text('Profile'));
        await t.pumpAndSettle();
        await t.scrollUntilVisible(
          find.text('Sign out'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await t.pumpAndSettle();
        await t.tap(find.text('Sign out'));
        await t.pumpAndSettle();
        expect(signed, false);
        expect(find.text('Sign in'), findsOneWidget);
        await t.tap(find.text('Forgot username or password?'));
        await t.pumpAndSettle();
        expect(find.text('Account recovery'), findsOneWidget);
      } else {
        if (action != 'notification') {
          expect(find.text('Did you complete this task?'), findsOneWidget);
          fail = action == 'failure';
          await t.tap(
            find.text(switch (action) {
              'later' => 'In 15 min',
              'failure' => 'No',
              _ => action,
            }),
          );
          await t.pumpAndSettle();
        }
        final saved = jsonDecode(raw)['days'][today]['tasks'][0];
        if (action == 'failure') {
          expect(saved['state'], isNull);
          expect(find.textContaining('Could not save'), findsOneWidget);
        } else if (action == 'later') {
          if (DateTime.now()
              .add(const Duration(minutes: 15))
              .isBefore(app.nextReset(DateTime.now()))) {
            expect(saved['state'], 'Postponed');
            expect(jsonDecode(alarms!).first['later'], greaterThan(0));
          }
        } else {
          expect(saved['state'], action == 'Yes' ? 'Done' : 'Not completed');
          expect(jsonDecode(alarms!).first['skip'], today);
        }
      }
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    });
  }
}
