part of 'main.dart';

const colors = [
  Color(0xff28a77b),
  Color(0xffefac42),
  Color(0xffd66274),
  Color(0xff9583dd),
  Color(0xff578aca),
  Color(0xff91a1ac),
];

class Insights extends StatefulWidget {
  final List<String> dates;
  final Map days;
  const Insights(this.dates, this.days, {super.key});
  @override
  State<Insights> createState() => _Insights();
}

class _Insights extends State<Insights> {
  int mode = 0, index = -1;
  @override
  Widget build(BuildContext context) {
    final dates = widget.dates.reversed.toList();
    final all = [for (final d in dates) ...widget.days[d]['tasks'] as List];
    final labels = [dates, states, groups][mode];
    final values = [
      [for (final d in dates) score(widget.days[d]['tasks'])],
      statusCounts(all),
      categoryScores(all),
    ][mode];
    final ix = index < 0 || index >= values.length
        ? (mode == 0 ? values.length - 1 : 0)
        : index;
    final delta = values.last - values.first;
    return Card.filled(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 6,
              children: [
                for (final (i, s) in ['Trend', 'Pie', 'Bar'].indexed)
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text(s),
                    selected: mode == i,
                    onSelected: (_) => setState(() {
                      mode = i;
                      index = -1;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '${labels[ix]}  ·  ${values[ix]}${mode == 1 ? ' tasks' : '%'}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (mode == 0)
              Text(
                dates.length < 2
                    ? 'One recorded day'
                    : '${delta > 0 ? '+' : ''}$delta percentage points since ${dates.first}',
              ),
            LayoutBuilder(
              builder: (_, constraints) {
                final w = constraints.maxWidth;
                void select(Offset p) {
                  int i;
                  if (mode == 1) {
                    final angle =
                        (math.atan2(p.dy - 90, p.dx - w / 2) + math.pi / 2) %
                        (2 * math.pi);
                    double v = angle * all.length / (2 * math.pi);
                    i = 0;
                    while (i < 5 && v >= values[i]) {
                      v -= values[i];
                      i++;
                    }
                  } else {
                    i = mode == 0
                        ? ((p.dx - 10) / (w - 20) * (values.length - 1)).round()
                        : (p.dx / w * 6).floor();
                  }
                  setState(() => index = i.clamp(0, values.length - 1));
                }

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => select(d.localPosition),
                  onHorizontalDragUpdate: (d) => select(d.localPosition),
                  child: CustomPaint(
                    size: Size(w, 180),
                    painter: Plot(
                      mode,
                      ix,
                      values,
                      Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                );
              },
            ),
            if (mode == 0)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(dates.first.substring(5)),
                  const Text('Drag to inspect'),
                  Text(dates.last.substring(5)),
                ],
              )
            else
              Wrap(
                spacing: 10,
                children: [
                  for (final (i, s) in labels.indexed)
                    InkWell(
                      onTap: () => setState(() => index = i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '● ',
                                style: TextStyle(color: colors[i]),
                              ),
                              TextSpan(
                                text: '$s ${values[i]}${mode == 2 ? '%' : ''}',
                                style: TextStyle(
                                  fontWeight: i == ix
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class Plot extends CustomPainter {
  final int mode, ix;
  final List<int> values;
  final Color ink;
  Plot(this.mode, this.ix, this.values, this.ink);
  @override
  void paint(Canvas c, Size s) {
    final p = Paint();
    final w = s.width;
    if (mode == 1) {
      double angle = -math.pi / 2;
      final total = values.reduce((a, b) => a + b);
      if (total == 0) return;
      for (final (i, n) in values.indexed) {
        final sweep = n * 2 * math.pi / total;
        c.drawArc(
          Rect.fromCircle(center: Offset(w / 2, 90), radius: i == ix ? 82 : 73),
          angle,
          sweep,
          true,
          p..color = colors[i],
        );
        angle += sweep;
      }
      return;
    }
    for (int j = 0; j <= 4; j++) {
      c.drawLine(
        Offset(0, 165 - j * 37.5),
        Offset(w, 165 - j * 37.5),
        p..color = ink.withValues(alpha: .14),
      );
    }
    Offset? last;
    for (final (i, n) in values.indexed) {
      final y = 165 - n * 1.5;
      if (mode == 2) {
        final bw = w / 6;
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB((i + .15) * bw, y, (i + .85) * bw, 165),
            const Radius.circular(6),
          ),
          p..color = colors[i].withValues(alpha: i == ix ? 1 : .65),
        );
      } else {
        final o = Offset(
          values.length == 1 ? w / 2 : 10 + (w - 20) * i / (values.length - 1),
          y,
        );
        p
          ..color = colors.first
          ..strokeWidth = 3;
        if (last != null) c.drawLine(last, o, p);
        c.drawCircle(
          o,
          i == ix ? 6 : 2,
          p..color = i == ix ? colors[1] : colors.first,
        );
        last = o;
      }
    }
  }

  @override
  bool shouldRepaint(Plot old) => true;
}

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _Login();
}

class _Login extends State<Login> {
  final user = TextEditingController(text: 'Jayesh'),
      pass = TextEditingController();
  bool busy = false, unlocked = false;
  String error = '';
  @override
  void dispose() {
    user.dispose();
    pass.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    bool ok = false;
    try {
      ok =
          user.text.trim() == 'Jayesh' &&
          await bridge.invokeMethod('login', pass.text) == true;
    } catch (_) {}
    if (!mounted) return;
    pass.clear();
    if (!ok) await Future.delayed(const Duration(seconds: 1));
    if (mounted)
      setState(() {
        unlocked = ok;
        busy = false;
        error = ok ? '' : 'Check your username and password.';
      });
  }

  @override
  Widget build(BuildContext context) => unlocked
      ? Garden(onLock: () => setState(() => unlocked = false))
      : Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircleAvatar(
                      radius: 52,
                      backgroundImage: AssetImage('hanuman.png'),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'J_Fitness',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 26),
                    TextField(
                      controller: user,
                      decoration: const InputDecoration(labelText: 'Username'),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: pass,
                      obscureText: true,
                      enableSuggestions: false,
                      autocorrect: false,
                      onSubmitted: (_) => submit(),
                      decoration: const InputDecoration(labelText: 'Password'),
                    ),
                    if (error.isNotEmpty) Text(error),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: busy ? null : submit,
                      child: Text(busy ? 'Checking…' : 'Sign in'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
}
