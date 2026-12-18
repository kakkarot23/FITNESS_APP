import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show compute;
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
part 'insights.dart';
part 'workbook.dart';

const bridge = MethodChannel('garden');
const groups = [
  'Fitness & food',
  'Learning',
  'Responsibilities',
  'Mind & spirit',
  'Character',
  'Recovery',
];
const weights = [20, 20, 20, 15, 15, 10];
const icons = [
  Icons.favorite_outline,
  Icons.menu_book,
  Icons.checklist,
  Icons.self_improvement,
  Icons.volunteer_activism_outlined,
  Icons.bedtime_outlined,
];
const values = [
  'Truthfulness|Correct a small mistake honestly.',
  'Respect|Listen without interrupting.',
  'Discipline|Finish one duty before entertainment.',
  'Courage|Start a conversation you have avoided.',
  'Compassion|Ask someone how they are really doing.',
  'Patience|Take a breath before responding.',
  'Humility|Give credit to someone who helped.',
  'Responsibility|Make a plan to repair a mistake.',
  'Loyalty|Follow through on a commitment.',
  'Forgiveness|Let go of a small resentment.',
  'Self-control|Put your phone away for a meal.',
  'Gratitude|Name three things you appreciate.',
  'Service|Help someone without expecting a reward.',
  'Wisdom|Consider the consequences before deciding.',
];
const routine = [
  '330|Wake up|2|clock',
  '340|Water intake|0|ml|2500',
  '345|Bed, hygiene & tidy room|2',
  '360|Prayer or meditation|3|min|15',
  '380|Workout or yoga|0|min|30',
  '435|Breakfast|0|meal',
  '470|Plan priorities|2',
  '480|Morning reading|1|book|30',
  '540|Focused study|1|min|120',
  '660|Screen break & stretch|5|min|5',
  '780|Lunch|0|meal',
  '810|Rest|5|min|15',
  '840|Technical practice|1|min|45',
  '1020|Walking|0|steps|5000',
  '1080|Evening reading|1|book|15',
  '1170|Dinner with family|0|meal',
  '1230|Daily kindness|4',
  '1260|Gratitude & lessons|3',
  '1290|Prepare tomorrow|2',
  '1320|Sleep|5|clock',
];
List defaults() => [
  for (final (i, s) in routine.indexed)
    () {
      final a = s.split('|');
      return <String, dynamic>{
        'id': 't$i',
        'name': a[1],
        'time': int.parse(a[0]),
        'g': int.parse(a[2]),
        'type': a.length > 3 ? a[3] : 'note',
        'goal': a.length > 4 ? int.parse(a[4]) : 1,
        'must': [0, 3, 4, 7, 16, 19].contains(i),
      };
    }(),
];
String fitnessDay(DateTime local) => day(
  DateTime.utc(local.year, local.month, local.day - (local.hour < 4 ? 1 : 0)),
);
DateTime nextReset(DateTime now) =>
    DateTime(now.year, now.month, now.day + (now.hour >= 4 ? 1 : 0), 4);
int routineMinute(int minute) => (minute + 1200) % 1440;
const forms = [
  'Normal Goku',
  'Super Saiyan',
  'Super Saiyan 2',
  'Super Saiyan 3',
  'Super Saiyan 4',
  'Super Saiyan God',
  'Super Saiyan Blue',
  'Ultra Instinct Sign',
  'Mastered Ultra Instinct',
];
int requiredTasks(int total, int percent) => (total * percent + 99) ~/ 100;
int formIndex(int completed, int target) =>
    target <= 0 ? 0 : (completed * 8 ~/ target).clamp(0, 8);
int unlockAt(int level, int target) => (level * target + 7) ~/ 8;
Widget portrait(int level, double size) => ClipRRect(
  borderRadius: BorderRadius.circular(size * .23),
  child: SizedBox.square(
    dimension: size,
    child: OverflowBox(
      minWidth: size * 3,
      maxWidth: size * 3,
      minHeight: size * 3,
      maxHeight: size * 3,
      alignment: Alignment(
        (level % 3 - 1).toDouble(),
        (level ~/ 3 - 1).toDouble(),
      ),
      child: Image.asset(
        'forms.png',
        fit: BoxFit.fill,
        semanticLabel: forms[level],
      ),
    ),
  ),
);

String day(DateTime d) => d.toIso8601String().substring(0, 10);
String clock(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
String unit(Map t) => switch (t['type']) {
  'book' => 'min',
  'min' => 'min',
  'ml' => 'ml',
  'steps' => 'steps',
  _ => '',
};
num fraction(Map t) => t['state'] == 'Done'
    ? 1
    : t['state'] == 'Partial'
    ? (t['actual'] ?? 0) / t['goal']
    : 0;
bool won(List l) =>
    l.isNotEmpty &&
    l.every((t) => t['must'] != true || fraction(t) == 1) &&
    l.any((t) => t['must'] == true);
int score(List l) {
  num sum = 0, total = 0;
  for (int i = 0; i < 6; i++) {
    final a = l.where((t) => t['g'] == i);
    if (a.isEmpty) continue;
    total += weights[i];
    sum += weights[i] * a.fold<num>(0, (s, t) => s + fraction(t)) / a.length;
  }
  return total == 0 ? 0 : (100 * sum / total).round();
}

void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'J_Fitness',
    theme: theme(Brightness.light),
    darkTheme: theme(Brightness.dark),
    home: const Login(),
  ),
);
ThemeData theme(Brightness b) => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color(0xff176348),
    brightness: b,
  ),
  scaffoldBackgroundColor: b == Brightness.light
      ? const Color(0xfff6f7ef)
      : const Color(0xff101915),
  inputDecorationTheme: const InputDecorationTheme(
    border: OutlineInputBorder(),
  ),
);

List<Map> dueTasks(List tasks, DateTime now) {
  final minute = routineMinute(now.hour * 60 + now.minute);
  int dueAt(Map t) {
    if (t['state'] == 'Postponed') return t['later'] as int;
    final d = DateTime.parse(fitnessDay(now));
    final int m = t['time'];
    return DateTime(
      d.year,
      d.month,
      d.day + (m < 240 ? 1 : 0),
      m ~/ 60,
      m % 60,
    ).millisecondsSinceEpoch;
  }

  return tasks
      .cast<Map>()
      .where(
        (t) => t['state'] == 'Postponed'
            ? dueAt(t) <= now.millisecondsSinceEpoch
            : t['state'] == null && routineMinute(t['time']) <= minute,
      )
      .toList()
    ..sort((a, b) => dueAt(b).compareTo(dueAt(a)));
}

class Garden extends StatefulWidget {
  final VoidCallback? onLock;
  final bool prompts;
  const Garden({super.key, this.onLock, this.prompts = true});
  @override
  State<Garden> createState() => _Garden();
}

class _Garden extends State<Garden> with WidgetsBindingObserver {
  bool supportsFiles = false, linked = false, writing = false, queued = false;
  Timer? retry;
  String syncStatus = 'No workbook linked';
  Future<void> syncBook({String? uri}) async {
    if (writing) {
      queued = true;
      return;
    }

    retry?.cancel();
    setState(() {
      writing = true;
      syncStatus = 'Writing Excel…';
    });
    try {
      final bytes = await compute(workbook, jsonEncode(db));
      if (!mounted) return;
      await bridge.invokeMethod('writeBook', {'uri': uri, 'bytes': bytes});
      if (!mounted) return;
      syncStatus =
          '${linked || uri != null ? 'File written' : 'Local Excel saved'} • ${TimeOfDay.now().format(context)}';
    } catch (_) {
      syncStatus = 'Write failed. Check Drive access or link again.';
      if (linked && uri == null && mounted)
        retry = Timer(const Duration(minutes: 2), () => syncBook());
    } finally {
      if (mounted) {
        setState(() => writing = false);
        if (queued) {
          queued = false;
          syncBook();
        }
      }
    }
  }

  Future<void> pickFile(String action) async {
    if (writing) return;
    try {
      final result = await bridge.invokeMethod(
        action,
        'J_Fitness_Jayesh_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      );
      if (result == null || !mounted) return;
      if (action == 'restore') {
        final restored = await compute(decodeBook, result as Uint8List);
        if (!mounted) return;
        if ((db['email'] ?? '') != '' && db['email'] != restored['email']) {
          throw const FormatException('Account mismatch');
        }
        final accept = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Replace local records?'),
            content: Text(
              'Restore ${restored['days'].length} days for ${restored['email'] ?? 'Jayesh'}? Back up first to keep current data. Automatic export will disconnect.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Restore'),
              ),
            ],
          ),
        );
        if (accept != true || !mounted) return;
        await bridge.invokeMethod('unlink');
        retry?.cancel();
        linked = false;
        restored['url'] = db['url'] ?? '';
        restored['model'] = db['model'] ?? '';
        final key = fitnessDay(DateTime.now());
        restored['days'][key] ??= {
          'tasks': jsonDecode(jsonEncode(restored['plan'])),
        };
        await bridge.invokeMethod('save', jsonEncode(restored));
        if (!mounted) return;
        db = restored;
        today = key;
        answer = '';
        syncStatus = 'Restored • link a new workbook';
        await save();
        return;
      }
      if (action == 'connect') {
        linked = true;
        await syncBook();
      } else {
        await syncBook(uri: result as String);
      }
    } catch (_) {
      if (mounted)
        setState(
          () => syncStatus =
              'Check file access, email and original J_Fitness backup.',
        );
    }
  }

  void account() {
    final mail = TextEditingController(text: db['email']);
    form(
      'Drive email',
      (_) => Column(
        children: [
          field(mail, 'Google account email'),
          const Text(
            'Use the same account in the Android Drive picker. This label does not sign you into Google.',
          ),
        ],
      ),
      () {
        final email = mail.text.trim().toLowerCase();
        if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email))
          return 'Enter a valid email.';
        db['email'] = email;
        return null;
      },
    );
  }

  Widget backups() => card(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Drive & Excel', style: Theme.of(context).textTheme.titleLarge),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(db['email'] ?? 'Add Drive email'),
          subtitle: const Text('Jayesh • local account'),
          trailing: const Icon(Icons.edit_outlined),
          onTap: linked || writing ? null : account,
        ),
        const Text(
          'Choose Google Drive and your account in the file picker. Your workbook includes private journal entries in readable form. Drive controls upload timing.',
        ),
        const SizedBox(height: 10),
        Text(syncStatus, style: const TextStyle(fontWeight: FontWeight.bold)),
        Wrap(
          spacing: 6,
          children: [
            FilledButton.icon(
              icon: const Icon(Icons.cloud_outlined),
              onPressed: writing
                  ? null
                  : linked
                  ? () => syncBook()
                  : db['email'] == null
                  ? account
                  : () => pickFile('connect'),
              label: Text(linked ? 'Sync now' : 'Link workbook'),
            ),
            OutlinedButton(
              onPressed: writing ? null : () => pickFile('export'),
              child: const Text('Back up'),
            ),
            OutlinedButton(
              onPressed: writing ? null : () => pickFile('restore'),
              child: const Text('Restore'),
            ),
            if (linked)
              TextButton(
                onPressed: writing
                    ? null
                    : () async {
                        await bridge.invokeMethod('unlink');
                        retry?.cancel();
                        if (mounted)
                          setState(() {
                            linked = false;
                            syncStatus = 'No workbook linked';
                          });
                      },
                child: const Text('Disconnect'),
              ),
            if (widget.onLock != null)
              TextButton(
                onPressed: writing ? null : widget.onLock,
                child: const Text('Sign out'),
              ),
          ],
        ),
      ],
    ),
  );

  Map db = {};
  int tab = 0, span = 7;
  String today = '', answer = '';
  bool allowed = false;
  Timer? timer, resetTimer;
  Map get days => db['days'];
  Map get log => days[today];
  List get tasks => log['tasks'];
  DateTime get date => DateTime.parse(today);
  String past(int n) => day(DateTime.utc(date.year, date.month, date.day - n));
  List<String> get virtue =>
      values[DateTime.utc(
                date.year,
                date.month,
                date.day,
              ).millisecondsSinceEpoch ~/
              86400000 %
              14]
          .split('|');
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void dispose() {
    retry?.cancel();
    bridge.setMethodCallHandler(null);
    timer?.cancel();
    resetTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  bool busyPrompt = false, foreground = true, checkingPrompt = false;
  final seen = <String>{};
  Map? pendingAction;
  void feedback(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
      );
  }

  Future<void> checkDue({bool opened = false, bool force = false}) async {
    if (!mounted || today.isEmpty || !foreground) return;
    if (checkingPrompt) {
      if (opened) {
        final payload = await bridge.invokeMethod('open');
        if (payload is Map) pendingAction = payload;
      }
      return;
    }
    checkingPrompt = true;
    try {
      if (opened) {
        final payload = await bridge.invokeMethod('open');
        if (payload is Map) pendingAction = payload;
      }
      if (!mounted || busyPrompt || ModalRoute.of(context)?.isCurrent != true)
        return;
      final request = pendingAction;
      pendingAction = null;
      if (request != null && request['day'] != today) {
        feedback('That reminder belongs to an earlier day.');
        return;
      }
      if (request == null &&
          !force &&
          (!widget.prompts || db['prompts'] == false))
        return;
      final now = DateTime.now();
      final due = dueTasks(tasks, now);
      final available = due
          .where((t) => force || !seen.contains(t['id']))
          .toList();
      Map? selected = request != null
          ? tasks.where((v) => v['id'] == request['id']).firstOrNull
          : available.firstOrNull;
      if (selected == null) {
        if (force) feedback('No unanswered tasks due right now.');
        return;
      }
      final t = selected;
      if (request != null &&
          ['Done', 'Skipped', 'Not completed'].contains(t['state'])) {
        feedback('Already reported. Tap the task to edit it.');
        return;
      }
      busyPrompt = true;
      final stamp = today;
      if (!force) {
        seen.addAll(due.map((v) => v['id'] as String));
      } else {
        seen.add(t['id']);
      }
      String? action = request?['action'];
      if (action == null || action == 'open') {
        action = await showDialog<String>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Did you complete this task?'),
            scrollable: true,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t['name'], style: Theme.of(c).textTheme.titleLarge),
                Text('Scheduled for ${clock(t['time'])}'),
                if (due.length > 1)
                  Text(
                    '${due.length} tasks awaiting a report. Use Due on Today to review the rest.',
                  ),
                const SizedBox(height: 12),
                const Text(
                  'Yes opens the report for required details. No records an incomplete task. You can change it later.',
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: const Text('Close'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(c, 'later'),
                child: const Text('In 15 min'),
              ),
              OutlinedButton(
                onPressed: () => Navigator.pop(c, 'no'),
                child: const Text('No'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, 'yes'),
                child: const Text('Yes'),
              ),
            ],
          ),
        );
      }
      if (!mounted || action == null || stamp != fitnessDay(DateTime.now()))
        return;
      if (action == 'yes' && t['type'] != 'note') {
        await report(t);
        return;
      }
      if (action == 'yes' && ['t16', 't17'].contains(t['id'])) {
        await report(t);
        return;
      }
      final old = Map<String, dynamic>.from(t);
      final later = action == 'later';
      if (later &&
          DateTime.now()
              .add(const Duration(minutes: 15))
              .isAfter(nextReset(DateTime.now()))) {
        feedback(
          'A 15-minute delay crosses the 4 AM reset. Please report manually.',
        );
        return;
      }
      if (later && !db['alerts']) {
        db['alerts'] = true;
        await requestAlerts();
      }
      t['state'] = later
          ? 'Postponed'
          : action == 'yes'
          ? 'Done'
          : 'Not completed';
      t['later'] = later
          ? DateTime.now()
                .add(const Duration(minutes: 15))
                .millisecondsSinceEpoch
          : 0;
      if (later) seen.remove(t['id']);
      t['reportedAt'] = DateTime.now().toIso8601String();
      answer = '';
      if (await save()) {
        await dismiss(t);
        feedback('${t['name']} • ${t['state']} saved');
      } else {
        t
          ..clear()
          ..addAll(old);
        seen.remove(t['id']);
        if (mounted) setState(() {});
      }
    } finally {
      checkingPrompt = false;
      busyPrompt = false;
      if (mounted &&
          foreground &&
          pendingAction != null &&
          ModalRoute.of(context)?.isCurrent == true)
        unawaited(checkDue());
    }
  }

  Future<void> requestAlerts() async {
    if (!allowed) {
      await bridge.invokeMethod('permission');
    }
  }

  Future<void> dismiss(Map t) async {
    try {
      await bridge.invokeMethod('dismiss', t['id']);
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.paused) seen.clear();
    if (foreground && today.isNotEmpty) unawaited(resumeApp());
  }

  Future<void> resumeApp() async {
    await refresh();
    if (mounted) await checkDue(opened: true);
  }

  Future<void> load() async {
    final connection = await bridge.invokeMethod('linked');
    linked = connection == true;
    supportsFiles = connection != null;
    final raw = await bridge.invokeMethod('load');
    if (!mounted) return;
    db = raw == null
        ? <String, dynamic>{
            'plan': defaults(),
            'days': <String, dynamic>{},
            'notes': <String, dynamic>{},
            'alerts': true,
          }
        : jsonDecode(raw);
    db['name'] ??= 'Jayesh';
    final first = db['reminderSetup'] != true;
    if (first && widget.prompts) db['alerts'] = true;
    db['reminderSetup'] = true;
    await refresh();
    if (!mounted) return;
    bridge.setMethodCallHandler((c) async {
      if (c.method == 'task') await resumeApp();
    });
    timer = Timer.periodic(const Duration(seconds: 15), (_) async {
      if (!foreground) return;
      await refresh();
      await checkDue();
    });
    if (first && widget.prompts && !allowed && db['alerts'])
      await requestAlerts();
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) checkDue(opened: true);
    });
    setState(() {});
  }

  Future<void> refresh() async {
    allowed = await bridge.invokeMethod('enabled');
    final now = fitnessDay(DateTime.now());
    if (!mounted) return;
    resetTimer?.cancel();
    final current = DateTime.now();
    resetTimer = Timer(nextReset(current).difference(current), refresh);
    if (today != now) {
      seen.clear();
      today = now;
      days[today] ??= {'tasks': jsonDecode(jsonEncode(db['plan']))};
      answer = '';
      await save();
    } else {
      setState(() {});
    }
  }

  Future<bool> save() async {
    log['target'] = targetPercent;
    setState(() {});
    final alarms = jsonEncode([
      if (db['alerts'])
        for (final t in tasks)
          {
            'id': t['id'],
            'time': t['time'],
            'name': t['name'],
            'later': t['later'] ?? 0,
            'skip':
                [
                  'Done',
                  'Skipped',
                  'Postponed',
                  'Not completed',
                ].contains(t['state'])
                ? today
                : '',
          },
    ]);
    try {
      final result = await bridge.invokeMethod('save', jsonEncode(db));
      if (result == false) throw StateError('Database did not confirm save');
    } catch (_) {
      feedback('Could not save to the database. Please retry.');
      return false;
    }
    if (mounted && supportsFiles) unawaited(syncBook());
    try {
      await bridge.invokeMethod('schedule', alarms);
    } catch (_) {
      feedback('Saved locally. Could not schedule reminders.');
    }
    return true;
  }

  Widget head(String s) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 10),
    child: Text(
      s,
      style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
    ),
  );
  Widget card(Widget child) => Card.filled(
    color: Theme.of(context).colorScheme.surfaceContainerLowest,
    margin: const EdgeInsets.only(bottom: 8),
    child: Padding(padding: const EdgeInsets.all(14), child: child),
  );
  Future<void> form(
    String title,
    Widget Function(StateSetter) content,
    String? Function() submit, {
    VoidCallback? remove,
    Map? reportTask,
  }) async {
    String? error;
    bool saving = false;
    final stamp = today;
    await showDialog(
      barrierDismissible: false,
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, update) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                content(update),
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(color: Theme.of(c).colorScheme.error),
                  ),
              ],
            ),
          ),
          actions: [
            if (remove != null)
              TextButton(
                onPressed: () {
                  if (stamp == today) {
                    remove();
                    save();
                  }
                  Navigator.pop(c);
                },
                child: const Text('Remove'),
              ),
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (stamp != fitnessDay(DateTime.now())) {
                        Navigator.pop(c);
                        refresh();
                        return;
                      }
                      final old = reportTask == null
                          ? null
                          : Map<String, dynamic>.from(reportTask);
                      final msg = submit();
                      if (msg != null) {
                        update(() => error = msg);
                        return;
                      }
                      update(() => saving = true);
                      if (reportTask?['state'] == 'Postponed' &&
                          db['alerts'] == false) {
                        db['alerts'] = true;
                        await requestAlerts();
                      }
                      final ok = await save();
                      if (!ok) {
                        if (old != null && reportTask != null) {
                          reportTask
                            ..clear()
                            ..addAll(old);
                          if (mounted) setState(() {});
                        }
                        if (c.mounted)
                          update(() {
                            saving = false;
                            error = 'Database save failed. Retry to keep this report.';
                          });
                        return;
                      }
                      if (reportTask != null) {
                        await dismiss(reportTask);
                        if (reportTask['state'] == 'Postponed')
                          seen.remove(reportTask['id']);
                      }
                      if (c.mounted) Navigator.pop(c);
                      feedback(
                        reportTask == null
                            ? 'Saved on this device'
                            : '${reportTask['name']} • ${reportTask['state']} saved',
                      );
                    },
              child: Text(saving ? 'Saving…' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }

  Widget field(
    TextEditingController v,
    String label, {
    bool number = false,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: TextField(
      controller: v,
      maxLines: lines,
      keyboardType: number ? TextInputType.number : null,
      decoration: InputDecoration(labelText: label),
    ),
  );
  Widget choose(
    List<String> list,
    String current,
    ValueChanged<String> change,
  ) => DropdownButton<String>(
    isExpanded: true,
    value: current,
    items: [for (final s in list) DropdownMenuItem(value: s, child: Text(s))],
    onChanged: (v) => change(v!),
  );
  Widget pick(int? m, ValueChanged<int> change) => TextButton.icon(
    icon: const Icon(Icons.schedule),
    label: Text(m == null ? 'Record actual time' : clock(m)),
    onPressed: () async {
      final a = await showTimePicker(
        context: context,
        initialTime: m == null
            ? TimeOfDay.now()
            : TimeOfDay(hour: m ~/ 60, minute: m % 60),
      );
      if (a != null) change(a.hour * 60 + a.minute);
    },
  );
  Future<void> report(Map t) {
    final u = unit(t), type = t['type'];
    final amount = TextEditingController(text: t['actual']?.toString()),
        note = TextEditingController(text: t['note']),
        book = TextEditingController(text: t['book']),
        pages = TextEditingController(text: t['pages']),
        reason = TextEditingController(text: t['reason']);
    int? when = t['when'];
    String action = 'Report';
    return form(
      t['name'],
      (set) => Column(
        children: [
          Text(
            'Scheduled ${clock(t['time'])}   ${u.isEmpty ? '' : '•  Goal ${t['goal']} $u'}',
          ),
          choose(
            ['Report', 'Postpone 15 min', 'Skip', 'Not completed'],
            action,
            (v) => set(() => action = v),
          ),
          if (action == 'Skip') field(reason, 'Reason for skipping'),
          if (action == 'Report') ...[
            if (type == 'clock') pick(when, (m) => set(() => when = m)),
            if (u.isNotEmpty) field(amount, 'Total today ($u)', number: true),
            if (type == 'ml')
              Wrap(
                children: [
                  for (final n in [150, 250, 500])
                    ActionChip(
                      label: Text('+$n'),
                      onPressed: () => amount.text =
                          ((int.tryParse(amount.text) ?? 0) + n).toString(),
                    ),
                ],
              ),
            if (type == 'book') ...[
              field(book, 'Book or material'),
              field(pages, 'Pages read', number: true),
            ],
            if (t['id'] == 't16') Text(virtue.join(' • ')),
            if (type != 'clock' && type != 'ml')
              field(note, switch (type) {
                'meal' => 'What did you eat?',
                'book' => 'What did you learn?',
                'min' => 'Activity or topic (optional)',
                'steps' => 'Notes (optional)',
                _ => 'What did you do?',
              }, lines: 2),
          ],
        ],
      ),
      () {
        final n = int.tryParse(amount.text);
        String status = 'Done';
        if (action == 'Report') {
          if (type == 'clock' && when == null) return 'Choose the actual time.';
          if (u.isNotEmpty && (n == null || n <= 0))
            return 'Enter a positive total.';
          if (type == 'book' &&
              (book.text.trim().isEmpty ||
                  (int.tryParse(pages.text) ?? 0) <= 0))
            return 'Add the title and pages read.';
          if (['note', 'meal', 'book'].contains(type) &&
              note.text.trim().isEmpty)
            return 'Add a short report.';
          if (u.isNotEmpty && n! < t['goal']) status = 'Partial';
          t.addAll(<String, dynamic>{
            'actual': n,
            'note': note.text.trim(),
            'book': book.text,
            'pages': pages.text,
            'when': when,
          });
        } else if (action == 'Skip') {
          if (reason.text.trim().isEmpty) return 'Please give a reason.';
          status = 'Skipped';
          t['reason'] = reason.text;
        } else if (action.startsWith('Postpone')) {
          if (DateTime.now()
              .add(const Duration(minutes: 15))
              .isAfter(nextReset(DateTime.now())))
            return 'Choose an outcome before the 4 AM reset.';
          status = 'Postponed';
        } else {
          status = action;
        }
        t['reportedAt'] = DateTime.now().toIso8601String();
        t['state'] = status;
        t['later'] = status == 'Postponed'
            ? DateTime.now()
                  .add(const Duration(minutes: 15))
                  .millisecondsSinceEpoch
            : 0;
        answer = '';
        return null;
      },
      reportTask: t,
    );
  }

  void edit([Map? item]) {
    final t = <String, dynamic>{...?item};
    final name = TextEditingController(text: t['name']),
        goal = TextEditingController(text: (t['goal'] ?? 30).toString());
    int time = t['time'] ?? 540, g = t['g'] ?? 2;
    bool must = t['must'] ?? false;
    String type = t['type'] ?? 'note';
    form(
      'Daily routine',
      (set) => Column(
        children: [
          field(name, 'Name'),
          pick(time, (v) => set(() => time = v)),
          choose(groups, groups[g], (v) => set(() => g = groups.indexOf(v))),
          if (item == null)
            choose(
              ['note', 'min', 'book', 'ml', 'steps', 'meal', 'clock'],
              type,
              (v) => set(() => type = v),
            ),
          if (unit({'type': type}).isNotEmpty)
            field(goal, 'Target (${unit({'type': type})})', number: true),
          SwitchListTile(
            value: must,
            onChanged: (v) => set(() => must = v),
            title: const Text('Essential'),
          ),
          const Text('Changes apply today and going forward.'),
        ],
      ),
      () {
        if (name.text.trim().isEmpty) return 'Add a name.';
        final n = int.tryParse(goal.text) ?? 0;
        if (n < 1) return 'Set a positive target.';
        if (!must && !tasks.any((a) => a != item && a['must']))
          return 'Keep one essential activity.';
        final spec = <String, dynamic>{
          'name': name.text.trim(),
          'time': time,
          'type': type,
          'goal': n,
          'g': g,
          'must': must,
          'id': t['id'] ?? DateTime.now().microsecondsSinceEpoch.toString(),
        };
        db['plan'].removeWhere((a) => a['id'] == spec['id']);
        db['plan'].add(spec);
        if (item == null) {
          tasks.add(<String, dynamic>{...spec});
        } else {
          item.addAll(spec);
          if (['Done', 'Partial'].contains(item['state']) &&
              unit(item).isNotEmpty)
            item['state'] = item['actual'] >= n ? 'Done' : 'Partial';
        }
        for (final l in [tasks, db['plan']]) {
          l.sort((a, b) => a['time'].compareTo(b['time']));
        }
        return null;
      },
      remove:
          item != null &&
              item['state'] == null &&
              tasks.any((a) => a != item && a['must'])
          ? () {
              tasks.remove(item);
              db['plan'].removeWhere((a) => a['id'] == item['id']);
            }
          : null,
    );
  }

  void write(Map map, String key, {String? label}) {
    final v = TextEditingController(text: map[key]);
    form(label ?? key, (_) => field(v, label ?? key, lines: 4), () {
      map[key] = v.text.trim();
      return null;
    });
  }

  String details(Map t) => [
    clock(t['time']),
    if (t['must']) 'Essential',
    if (unit(t) != '') "${t['actual'] ?? 0}/${t['goal']} ${unit(t)}",
    if (t['when'] != null) 'Actual ${clock(t['when'])}',
    t['state'] ?? 'Pending',
    if (t['state'] == 'Skipped') t['reason'],
    if (t['state'] == 'Postponed')
      TimeOfDay.fromDateTime(DateTime.fromMillisecondsSinceEpoch(t['later']))
          .format(context),
  ].join(' · ');
  Widget row(Map t) => Card.filled(
    color: Theme.of(context).colorScheme.surfaceContainerLowest,
    margin: const EdgeInsets.only(bottom: 7),
    child: ListTile(
      onTap: () => report(t),
      leading: CircleAvatar(
        child: Icon(fraction(t) == 1 ? Icons.check : icons[t['g']]),
      ),
      title: Text(t['name']),
      subtitle: Text(details(t)),
      trailing: IconButton(
        onPressed: () => edit(t),
        icon: const Icon(Icons.tune),
        tooltip: 'Edit routine',
      ),
    ),
  );
  int get targetPercent => db['minimum'] ?? 100;
  int get goalCount => requiredTasks(tasks.length, targetPercent);
  int get completed => tasks.where((t) => t['state'] == 'Done').length;
  int get level => formIndex(completed, goalCount);
  void settings() {
    int limit = targetPercent;
    bool prompts = db['prompts'] != false;
    bool alerts = db['alerts'];
    final name = TextEditingController(text: db['name']);
    form(
      'Settings',
      (update) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          field(name, 'Profile name'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Due task pop-ups'),
            value: prompts,
            onChanged: (v) => update(() => prompts = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Daily reminders'),
            value: alerts,
            onChanged: (v) => update(() => alerts = v),
          ),
          if (!allowed)
            TextButton(
              onPressed: () => bridge.invokeMethod('settings'),
              child: const Text('Allow notifications in Android'),
            ),
          head('Daily minimum'),
          Text(
            '$limit%  •  ${requiredTasks(tasks.length, limit)} of ${tasks.length} tasks',
          ),
          Slider(
            value: limit.toDouble(),
            min: 5,
            max: 100,
            divisions: 19,
            label: '$limit%',
            onChanged: (v) => update(() => limit = v.round()),
          ),
          const Text(
            'Reach this many completed tasks to unlock Mastered Ultra Instinct. Partial reports count toward your score only. The tree still needs all essential tasks.',
          ),
          const SizedBox(height: 12),
          const Text('Daily reset  •  4:00 AM local time'),
        ],
      ),
      () {
        db['prompts'] = prompts;
        db['alerts'] = alerts;
        if (alerts && !allowed) unawaited(requestAlerts());
        db['minimum'] = limit;
        db['name'] = name.text.trim();
        return null;
      },
    );
  }

  Widget powerCard({bool full = false}) {
    final i = level;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: const Color(0xff172238),
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: full ? settings : () => setState(() => tab = 4),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 450),
                  child: KeyedSubtree(key: ValueKey(i), child: portrait(i, 86)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: DefaultTextStyle(
                    style: const TextStyle(
                      fontFamily: 'Roboto',
                      color: Colors.white,
                      fontSize: 13,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'DAILY PROFILE  •  ${i + 1}/9',
                                style: const TextStyle(
                                  color: Color(0xffffce77),
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                            Icon(
                              full
                                  ? Icons.settings_outlined
                                  : Icons.chevron_right,
                              color: Colors.white,
                              size: 18,
                            ),
                          ],
                        ),
                        Text(
                          forms[i],
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: (completed / goalCount).clamp(0.0, 1.0),
                          color: const Color(0xffffbf58),
                          backgroundColor: Colors.white24,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        const SizedBox(height: 7),
                        Text('$completed of $goalCount needed  ·  4 AM reset'),
                        if (i < 8)
                          Text(
                            '${unlockAt(i + 1, goalCount) - completed} more for ${forms[i + 1]}',
                          )
                        else
                          const Text('Daily minimum reached!'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> profile() => [
    head((db['name'] ?? '') == '' ? 'My profile' : db['name']),
    powerCard(full: true),
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.tune),
      title: Text('Daily minimum • $targetPercent%'),
      subtitle: const Text('Change your target or name'),
      onTap: settings,
    ),
    backups(),
    head('Today’s transformations'),
    const Text(
      'Only completed tasks unlock forms. With a small target, one task can unlock several forms.',
    ),
    for (final (i, name) in forms.indexed)
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: portrait(i, 46),
        title: Text(name),
        subtitle: Text(
          i == 0 ? 'Starting form' : '${unlockAt(i, goalCount)} completed',
        ),
        trailing: Icon(
          i == level
              ? Icons.stars
              : i < level
              ? Icons.check_circle_outline
              : Icons.lock_outline,
        ),
      ),
    head('Lifetime growth'),
    Text(
      'Each essential day adds energy. Every 365 growth days adds a year to your garden. Daily resets preserve your tree and records.',
    ),
  ];

  List<Widget> home() {
    final count = tasks.where((t) => fraction(t) == 1).length;
    final energy = days.values.where((d) => won(d['tasks'])).length;
    int streak = 0;
    final off = won(tasks) ? 0 : 1;
    while (won(days[past(streak + off)]?['tasks'] ?? [])) {
      streak++;
    }
    final stage = energy >= 90
        ? 4
        : energy >= 30
        ? 3
        : energy >= 7
        ? 2
        : energy > 0
        ? 1
        : 0;
    final now = DateTime.now();
    final minute = now.hour * 60 + now.minute;
    final ordered = List.of(tasks)
      ..sort(
        (a, b) => routineMinute(a['time']).compareTo(routineMinute(b['time'])),
      );
    final next = ordered
        .where(
          (t) =>
              routineMinute(t['time']) >= routineMinute(minute) &&
              t['state'] == null,
        )
        .firstOrNull;
    return [
      Text(
        '${['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][date.weekday - 1]}  •  $today',
        style: Theme.of(context).textTheme.labelLarge,
      ),
      head(
        'Good ${now.hour < 12
            ? 'morning'
            : now.hour < 17
            ? 'afternoon'
            : 'evening'}${(db['name'] ?? '') == '' ? '' : ', ${db['name']}'}',
      ),
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: const LinearGradient(
            colors: [Color(0xff103f37), Color(0xff24765b)],
            end: Alignment.bottomRight,
          ),
        ),
        child: DefaultTextStyle(
          style: const TextStyle(
            fontFamily: 'Roboto',
            color: Colors.white,
            fontSize: 14,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'TREE OF LIFE',
                          style: TextStyle(
                            letterSpacing: 2,
                            color: Color(0xffd5eaa5),
                          ),
                        ),
                        Text(
                          [
                            'Seed',
                            'Sprout',
                            'Tree',
                            'Fruit tree',
                            'Garden',
                          ][stage],
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '$energy growth days\n${energy ~/ 365} years · ${energy % 365}/365 days\n${won(tasks) ? 'Energy earned today' : 'Finish essentials to grow'}',
                        ),
                      ],
                    ),
                  ),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.6, end: 1),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.easeOutBack,
                    builder: (_, v, child) =>
                        Transform.scale(scale: v, child: child),
                    child: CustomPaint(
                      size: const Size(116, 132),
                      painter: Tree(stage),
                    ),
                  ),
                ],
              ),
              LinearProgressIndicator(
                value: count / tasks.length,
                minHeight: 7,
                borderRadius: BorderRadius.circular(6),
                color: const Color(0xffffca68),
                backgroundColor: Colors.white24,
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 16,
                children: [
                  Text('$count/${tasks.length} done'),
                  Text('${score(tasks)}% score'),
                  Text('$streak day streak'),
                ],
              ),
            ],
          ),
        ),
      ),
      powerCard(),
      if (db['alerts'] && !allowed)
        ListTile(
          leading: const Icon(Icons.notifications_off_outlined),
          title: const Text('Allow task notifications'),
          subtitle: const Text('Open Android settings to enable reminders.'),
          onTap: () => bridge.invokeMethod('settings'),
        ),
      if (next != null)
        ListTile(
          onTap: () => report(next),
          leading: const Icon(Icons.notifications_none),
          title: Text('Up next  ·  ${clock(next['time'])}'),
          subtitle: Text(next['name']),
          trailing: const Icon(Icons.chevron_right),
        ),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: head('Today’s routine')),
          TextButton(
            onPressed: () => checkDue(force: true),
            child: Text('Due (${dueTasks(tasks, now).length})'),
          ),
          TextButton.icon(
            onPressed: () => edit(),
            icon: const Icon(Icons.add),
            label: const Text('Add'),
          ),
        ],
      ),
      for (final t in ordered) row(t),
    ];
  }

  List<Widget> journal() => [
    head('Daily practice'),
    card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Inspired by Shri Ram'),
          head(virtue.first),
          Text(virtue.last),
          TextButton(
            onPressed: () => write(log, 'Evening reflection'),
            child: const Text('Reflect on today'),
          ),
        ],
      ),
    ),
    for (final k in [
      'Evening reflection',
      'Three things I appreciate',
      'Anger, triggers & lessons',
      'Spending & savings',
      'Screen time by app',
      'Meals & drinks',
      'Tomorrow’s priorities',
    ])
      entry(log, k),
    head('Personal plans'),
    for (final k in [
      'Book library',
      'Learning roadmap',
      'Goals • ${today.substring(0, 7)}',
    ])
      entry(db['notes'], k),
  ];
  Widget entry(Map map, String key) => Card(
    child: ListTile(
      title: Text(key),
      subtitle: Text((map[key] ?? '') == '' ? 'Tap to write' : map[key]),
      trailing: const Icon(Icons.edit_outlined),
      onTap: () => write(map, key),
    ),
  );
  List<Widget> review() {
    final dates = [for (int i = 0; i < span; i++) past(i)];
    final logs = dates.where(days.containsKey).toList();
    final scores = logs.map((d) => score(days[d]['tasks']));
    return [
      head('Your progress'),
      SegmentedButton<int>(
        segments: const [
          ButtonSegment(value: 7, label: Text('7 days')),
          ButtonSegment(value: 30, label: Text('30 days')),
          ButtonSegment(value: 90, label: Text('90 days')),
        ],
        selected: {span},
        onSelectionChanged: (v) => setState(() => span = v.first),
      ),
      head(
        '${(scores.reduce((a, b) => a + b) / logs.length).round()}% average score',
      ),
      Text(
        '${logs.length} recorded days • ${logs.where((d) => won(days[d]['tasks'])).length} growth days\nUnrecorded days break streaks and are excluded from averages.',
      ),
      Insights(logs, days, key: ValueKey(span)),
      head('By category'),
      for (final (i, g) in groups.indexed)
        Builder(
          builder: (_) {
            final l = logs
                .expand((d) => days[d]['tasks'] as List)
                .where((t) => t['g'] == i);
            final v = l.isEmpty
                ? 0.0
                : l.fold<num>(0, (a, t) => a + fraction(t)) / l.length;
            return ListTile(
              title: Text(g),
              subtitle: LinearProgressIndicator(value: v),
              trailing: Text('${(v * 100).round()}%'),
            );
          },
        ),
      head('Growth rewards'),
      const Text(
        '1 day · Sprout    7 days · Tree\n30 days · Fruit tree    90 days · Garden\nEach day with all essential reports earns one growth day.',
      ),
      head('Daily records'),
      for (final d in logs)
        ExpansionTile(
          title: Text('$d   •   ${score(days[d]['tasks'])}%'),
          children: [
            for (final t in days[d]['tasks'])
              ListTile(
                title: Text(t['name']),
                subtitle: Text(
                  [
                    details(t),
                    if ((t['book'] ?? '') != '')
                      "${t['book']} · ${t['pages']} pages",
                    t['note'] ?? '',
                  ].join('\n').trim(),
                ),
              ),
            for (final k in days[d].keys)
              if (k != 'tasks' && k != 'target')
                ListTile(title: Text(k), subtitle: Text(days[d][k])),
          ],
        ),
    ];
  }

  Future<void> ai() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    setState(() => answer = 'Thinking…');
    try {
      final uri = Uri.parse(db['url']);
      if (uri.scheme != 'https') throw Exception();
      final req = await client.postUrl(uri);
      req.headers.contentType = ContentType.json;
      req.followRedirects = false;
      req.write(
        jsonEncode({
          'model': db['model'],
          'messages': [
            {
              'role': 'user',
              'content':
                  'Give two short encouraging habit suggestions. No medical advice. Today category, completion percent: ${tasks.map((t) => [groups[t['g']], (fraction(t) * 100).round()]).toList()}. Last week scores: ${[for (int i = 0; i < 7; i++)
                    if (days[past(i)] != null) score(days[past(i)]['tasks'])]}',
            },
          ],
        }),
      );
      final response = await req.close().timeout(const Duration(seconds: 25));
      answer =
          jsonDecode(
                await utf8.decoder
                    .bind(response)
                    .join()
                    .timeout(const Duration(seconds: 25)),
              )['choices'][0]['message']['content']
              as String;
    } catch (_) {
      answer =
          'Unable to reach the model. Check the HTTPS endpoint and model name.';
    } finally {
      client.close(force: true);
      if (mounted) setState(() {});
    }
  }

  List<Widget> mentor() {
    final pending =
        tasks.where((t) => fraction(t) < 1 && t['state'] != 'Skipped').toList()
          ..sort((a, b) => (b['must'] ? 1 : 0) - (a['must'] ? 1 : 0));
    final t = pending.firstOrNull;
    return [
      head('Daily mentor'),
      card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${tasks.where((t) => fraction(t) == 1).length} activities complete today. ${won(tasks) ? 'Your tree earned energy today.' : 'Every small effort counts.'}',
            ),
            if (t != null) ...[
              head(t['name']),
              Text(
                [
                  'Try a small, manageable step and record what you actually did.',
                  'Choose one idea to explain in your own words after a short focus session.',
                  'Clear one distraction and start with a two-minute action.',
                  'Take a quiet moment to notice your breathing.',
                  '${virtue.last} Reflect on how it felt.',
                  'Protect your rest time by putting your phone aside.',
                ][t['g']],
              ),
              TextButton(
                onPressed: () => report(t),
                child: const Text('Record progress'),
              ),
            ] else
              const Text('Take a moment to reflect on the day.'),
          ],
        ),
      ),
      head('AI reflection'),
      const Text(
        'Optional. Connect your own HTTPS chat completions proxy. Only category progress and recent scores are sent when you tap Ask AI. Keep API keys on your server.',
      ),
      entry(db, 'url'),
      entry(db, 'model'),
      FilledButton(
        onPressed:
            (db['url'] ?? '') == '' ||
                (db['model'] ?? '') == '' ||
                answer == 'Thinking…'
            ? null
            : ai,
        child: const Text('Ask AI'),
      ),
      Text(answer),
      head('Preferences'),
      if (!allowed)
        TextButton(
          onPressed: () => bridge.invokeMethod('settings'),
          child: const Text('Open Android notification settings'),
        ),
      entry(db, 'name'),
      SwitchListTile(
        title: const Text('Daily reminders'),
        subtitle: Text(
          allowed
              ? 'Android may delay alerts to save battery.'
              : 'Allow notifications in Android settings.',
        ),
        value: db['alerts'],
        onChanged: (v) async {
          db['alerts'] = v;
          await save();
          if (v && !allowed) await bridge.invokeMethod('permission');
        },
      ),
      const Text(
        'Records stay on this device. Uninstalling removes your history.',
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (today.isEmpty)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: const Padding(
          padding: EdgeInsets.all(8),
          child: CircleAvatar(backgroundImage: AssetImage('hanuman.png')),
        ),
        title: const Text(
          'J_Fitness',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: "Settings",
            onPressed: settings,
            icon: const Icon(Icons.settings_outlined),
          ),
          IconButton(
            onPressed: () => setState(() => tab = 3),
            icon: Icon(
              db['alerts'] && allowed
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_off_outlined,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          key: ValueKey(tab),
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
          children: [home, journal, review, mentor, profile][tab](),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.spa_outlined), label: 'Today'),
          NavigationDestination(icon: Icon(Icons.edit_note), label: 'Journal'),
          NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Progress'),
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            label: 'Mentor',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class Tree extends CustomPainter {
  final int stage;
  Tree(this.stage);
  @override
  void paint(Canvas c, Size s) {
    final p = Paint();
    void oval(double x, double y, double w, double h, int color) => c.drawOval(
      Rect.fromCenter(center: Offset(x, y), width: w, height: h),
      p..color = Color(color),
    );
    oval(58, 64, 108, 108, 0x1affffff);
    oval(58, 104, 100, 22, 0xff87ba79);
    oval(58, 100, 76, 17, 0xff926043);
    if (stage == 0) {
      oval(58, 87, 29, 36, 0xffefb45b);
      oval(53, 82, 9, 14, 0xffffdf92);
    } else {
      c.drawLine(
        const Offset(58, 100),
        const Offset(58, 53),
        p
          ..strokeWidth = stage == 1 ? 4 : 10
          ..color = const Color(0xffc49357),
      );
      if (stage == 1) {
        oval(41, 57, 38, 21, 0xffa6db72);
        oval(74, 45, 38, 24, 0xffd2ed86);
      } else {
        oval(35, 59, 58, 55, 0xff60af64);
        oval(80, 59, 59, 57, 0xff8fce62);
        oval(56, 38, 62, 59, 0xffb6df6d);
        if (stage >= 3) {
          for (final a in [
            const Offset(32, 54),
            const Offset(64, 31),
            const Offset(82, 62),
            const Offset(54, 71),
          ]) {
            oval(a.dx, a.dy, 12, 13, 0xffff8c40);
          }
        }
        if (stage == 4) {
          for (int i = 0; i < 6; i++) {
            oval(20 + i * 15, 106, 9, 9, 0xffffd976);
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(Tree old) => old.stage != stage;
}
