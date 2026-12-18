import 'dart:convert';

import 'package:flutter/services.dart';

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:j_fitness/main.dart' as app;

void main() {
  testWidgets('Capture documentation with synthetic data', (t) async {
    t.view.physicalSize = const Size(412, 910);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.runAsync(() async {
      final root = Platform.environment['FLUTTER_ROOT']!;
      final fonts = Directory('$root/bin/cache/artifacts/material_fonts')
          .listSync();
      for (final family in ['Roboto', 'MaterialIcons']) {
        final loader = FontLoader(family);
        for (final file in fonts.whereType<File>()) {
          final name = file.uri.pathSegments.last.toLowerCase();
          if ((family == 'Roboto' &&
                  [
                    'roboto-regular.ttf',
                    'roboto-bold.ttf',
                    'roboto-medium.ttf',
                  ].contains(name)) ||
              (family == 'MaterialIcons' &&
                  name == 'materialicons-regular.otf')) {
            loader.addFont(
              Future.value(ByteData.sublistView(file.readAsBytesSync())),
            );
          }
        }
        await loader.load();
      }
    });
    final now = DateTime.parse(app.fitnessDay(DateTime.now()));
    final days = <String, dynamic>{};
    for (int n = 0; n < 40; n++) {
      final tasks = jsonDecode(jsonEncode(app.defaults())) as List;
      final done = [12, 18, 13, 16, 10, 14, 8][n % 7];
      for (final (i, v) in tasks.indexed) {
        if (i < done || n > 6 && v['must']) {
          v['state'] = 'Done';
          if (app.unit(v) != '') v['actual'] = v['goal'];
          if (v['type'] == 'clock') v['when'] = v['time'];
          if (v['type'] == 'book') {
            v['book'] = 'The Art of Focus';
            v['pages'] = '12';
            v['note'] = 'Start with one clear priority.';
          } else if (v['type'] == 'meal') {
            v['note'] = 'Oats, fruit and yogurt';
          } else if (v['type'] == 'min') {
            v['note'] = 'Morning mobility';
          }
        } else if (i == 13) {
          v['state'] = 'Partial';
          v['actual'] = 3200;
        } else if (n > 0 && i == 14) {
          v['state'] = 'Skipped';
          v['reason'] = 'Travel';
        }
      }
      days[app.day(DateTime.utc(now.year, now.month, now.day - n))] = {
        'tasks': tasks,
        'Three things I appreciate':
            'A quiet morning, a long walk and a good book.',
        'Evening reflection': 'I made time to listen today.',
      };
    }
    final raw = jsonEncode({
      'days': days,
      'plan': app.defaults(),
      'name': 'Jayesh',
      'alerts': true,
      'prompts': false,
      'minimum': 80,
      'notes': {'Learning roadmap': 'Dart, Flutter and testing'},
    });
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      app.bridge,
      (c) async => switch (c.method) {
        'login' || 'enabled' => true,
        'load' => raw,
        'restore' => app.workbook(raw),
        _ => null,
      },
    );
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: app
              .theme(Brightness.light)
              .copyWith(
                textTheme: app
                    .theme(Brightness.light)
                    .textTheme
                    .apply(fontFamily: "Roboto"),
              ),
          home: const app.Login(),
        ),
      ),
    );
    await t.runAsync(() async {
      for (final path in ['hanuman.png', 'forms.png']) {
        await precacheImage(
          AssetImage(path),
          t.element(find.byType(app.Login)),
        );
      }
    });
    Future<void> shot(String name) async {
      await t.pumpAndSettle();
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1.5);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('docs/screenshots/$name.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    Future<void> tap(String s) async {
      await t.tap(find.text(s).last);
      await t.pumpAndSettle();
    }

    Future<void> reveal(String s) async {
      await t.scrollUntilVisible(
        find.text(s),
        180,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 28,
      );
      await Scrollable.ensureVisible(t.element(find.text(s)), alignment: .28);
      await t.pumpAndSettle();
    }

    await shot('login');
    await tap('Sign in');
    await shot('today');
    await t.tap(find.byTooltip('Settings'));
    await shot('settings');
    await tap('Cancel');
    await reveal('Today’s routine');
    await shot('routine');
    await tap('Add');
    await shot('add');
    await tap('Cancel');
    await t.tap(find.byTooltip('Edit routine').first);
    await shot('edit');
    await tap('Cancel');
    for (final item in {
      'Wake up': 'clock',
      'Water intake': 'water',
      'Workout or yoga': 'exercise',
      'Breakfast': 'meal',
      'Morning reading': 'reading',
      'Walking': 'steps',
      'Daily kindness': 'kindness',
    }.entries) {
      await reveal(item.key);
      await tap(item.key);
      await shot(item.value);
      if (item.value == 'steps') {
        await tap('Report');
        await shot('status');
        await tap('Skip');
        await shot('skip');
      }
      if (item.value == 'clock') {
        await tap('05:30');
        await shot('time');
        await t.tap(find.byType(TextButton).last);
        await t.pumpAndSettle();
      }
      await tap('Cancel');
    }
    await tap('Journal');
    await shot('journal');
    await tap('Reflect on today');
    await shot('reflection');
    await tap('Cancel');
    await reveal('Personal plans');
    await shot('plans');
    await tap('Progress');
    await shot('trend');
    await tap('Pie');
    await shot('pie');
    await tap('Bar');
    await shot('bar');
    await reveal('Growth rewards');
    await shot('categories');
    await reveal('Daily records');
    await t.tap(find.byType(ExpansionTile).first);
    await t.pumpAndSettle();
    await shot('history');
    await tap('Mentor');
    await shot('mentor');
    await reveal('Preferences');
    await shot('preferences');
    await tap('url');
    await shot('endpoint');
    await tap('Cancel');
    await tap('Profile');
    await shot('profile');
    await reveal('Drive & Excel');
    await shot('drive');
    await tap('Add Drive email');
    await shot('email');
    await tap('Cancel');
    await t.runAsync(() async {
      await t.tap(find.text('Restore'));
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await t.pumpAndSettle();
    expect(find.text('Replace local records?'), findsOneWidget);
    await shot('restore');
    await tap('Cancel');
    await reveal('Lifetime growth');
    await shot('forms');
    await t.pumpWidget(const SizedBox());
  }, timeout: const Timeout(Duration(minutes: 5)));
}
