part of 'main.dart';

const states = [
  'Done',
  'Partial',
  'Skipped',
  'Postponed',
  'Not completed',
  'Pending',
];
List<int> statusCounts(List tasks) => [
  for (final s in states)
    tasks.where((t) => (t['state'] ?? 'Pending') == s).length,
];
List<int> categoryScores(List tasks) => [
  for (int i = 0; i < 6; i++)
    () {
      final a = tasks.where((t) => t['g'] == i);
      return a.isEmpty
          ? 0
          : (100 * a.fold<num>(0, (v, t) => v + fraction(t)) / a.length)
                .round();
    }(),
];
String esc(Object? x) => const HtmlEscape(HtmlEscapeMode.element).convert(
  (x ?? '').toString().replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), ''),
);
const rel =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const ns = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
String relationships(List<List<String>> links) =>
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">${[for (final (i, l) in links.indexed) '<Relationship Id="rId${i + 1}" Type="$rel/${l.first}" Target="${l.last}"/>'].join()}</Relationships>';
String sheet(List<List> rows, {bool drawing = false}) {
  final out = StringBuffer(
    '<worksheet xmlns="$ns" xmlns:r="$rel"><sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" state="frozen"/></sheetView></sheetViews><cols><col min="1" max="24" width="24" customWidth="1"/></cols><sheetData>',
  );
  for (final (i, row) in rows.indexed) {
    out.write('<row r="${i + 1}">');
    for (final (j, v) in row.indexed) {
      final ref = '${String.fromCharCode(65 + j)}${i + 1}';
      out.write(
        v is num
            ? '<c r="$ref"><v>$v</v></c>'
            : '<c r="$ref" t="inlineStr"><is><t xml:space="preserve">${esc(v)}</t></is></c>',
      );
    }
    out.write('</row>');
  }
  out.write(
    '</sheetData>${drawing ? '<drawing r:id="rId1"/>' : ''}</worksheet>',
  );
  return out.toString();
}

String chart(
  String kind,
  String title,
  String source,
  String col,
  List labels,
  List numbers,
) {
  final pie = kind == 'pie';
  String data(String column, String type, List values) =>
      '<c:${type}Ref><c:f>$source!\$$column\$2:\$$column\$${values.length + 1}</c:f><c:${type}Cache><c:ptCount val="${values.length}"/>${[for (final (i, v) in values.indexed) '<c:pt idx="$i"><c:v>${esc(v)}</c:v></c:pt>'].join()}</c:${type}Cache></c:${type}Ref>';
  return '''<c:chartSpace xmlns:c="http://schemas.openxmlformats.org/drawingml/2006/chart" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"><c:chart><c:title><c:tx><c:rich><a:bodyPr/><a:lstStyle/><a:p><a:r><a:t>$title</a:t></a:r></a:p></c:rich></c:tx></c:title><c:plotArea><c:layout/><c:${kind}Chart>
 ${kind == 'bar'
      ? '<c:barDir val="col"/><c:grouping val="clustered"/>'
      : kind == 'line'
      ? '<c:grouping val="standard"/>'
      : ''}
 <c:varyColors val="${pie ? 1 : 0}"/><c:ser><c:idx val="0"/><c:order val="0"/><c:tx><c:v>$title</c:v></c:tx><c:cat>${data('A', 'str', labels)}</c:cat><c:val>${data(col, 'num', numbers)}</c:val></c:ser>
 ${pie ? '' : '<c:axId val="1"/><c:axId val="2"/>'}</c:${kind}Chart>
 ${pie ? '' : '<c:catAx><c:axId val="1"/><c:scaling><c:orientation val="minMax"/></c:scaling><c:axPos val="b"/><c:crossAx val="2"/></c:catAx><c:valAx><c:axId val="2"/><c:scaling><c:max val="100"/><c:min val="0"/></c:scaling><c:axPos val="l"/><c:majorGridlines/><c:crossAx val="1"/></c:valAx>'}
 </c:plotArea>${pie ? '<c:legend><c:legendPos val="r"/></c:legend>' : ''}</c:chart></c:chartSpace>''';
}

Uint8List workbook(String raw) {
  final db = jsonDecode(raw) as Map;
  final Map days = db['days'];
  final dates = days.keys.cast<String>().toList()..sort();
  final all = [for (final d in dates) ...days[d]['tasks'] as List];
  final totals = statusCounts(all), categories = categoryScores(all);
  final scores = [for (final d in dates) score(days[d]['tasks'])];
  final rows = <String, List<List>>{
    'Dashboard': [
      ['J_Fitness', db['email'] ?? 'Jayesh', 'Lifetime charts'],
    ],
    'Daily': [
      ['Date', 'Score %', 'Done', 'Total', 'Growth day', 'Form', 'Minimum %'],
      for (final (i, d) in dates.indexed)
        () {
          final List l = days[d]['tasks'];
          final n = statusCounts(l).first;
          final p = days[d]['target'] ?? 100;
          return [
            d,
            scores[i],
            n,
            l.length,
            won(l) ? 1 : 0,
            forms[formIndex(n, requiredTasks(l.length, p))],
            p,
          ];
        }(),
    ],
    'Activities': [
      [
        'Date',
        'Task',
        'Category',
        'Scheduled',
        'Status',
        'Goal',
        'Units',
        'Actual',
        'Clock',
        'Notes',
        'Book',
        'Pages',
        'Reason',
        'Essential',
        'Postponed until',
      ],
      for (final d in dates)
        for (final t in days[d]['tasks'])
          [
            d,
            t['name'],
            groups[t['g']],
            clock(t['time']),
            t['state'] ?? 'Pending',
            t['goal'],
            unit(t),
            t['actual'],
            if (t['when'] != null) clock(t['when']) else '',
            t['note'],
            t['book'],
            t['pages'],
            t['reason'],
            t['must'],
            if ((t['later'] ?? 0) > 0)
              DateTime.fromMillisecondsSinceEpoch(t['later']).toString()
            else
              '',
          ],
    ],
    'Journal': [
      ['Date', 'Topic', 'Entry'],
      for (final d in dates)
        for (final k in days[d].keys)
          if (!['tasks', 'target'].contains(k)) [d, k, days[d][k]],
      for (final k in db['notes'].keys) ['Personal', k, db['notes'][k]],
    ],
    'Status': [
      ['Status', 'Count'],
      for (final (i, s) in states.indexed) [s, totals[i]],
    ],
    'Categories': [
      ['Category', 'Completion %'],
      for (final (i, g) in groups.indexed) [g, categories[i]],
    ],
    'Profile': [
      ['Setting', 'Value'],
      ['Login', 'Jayesh'],
      for (final k in ['name', 'email', 'minimum', 'alerts', 'model'])
        [k, db[k]],
    ],
    'Routine': [
      ['Task', 'Time', 'Category', 'Goal', 'Type', 'Essential'],
      for (final t in db['plan'])
        [
          t['name'],
          clock(t['time']),
          groups[t['g']],
          t['goal'],
          t['type'],
          t['must'],
        ],
    ],
  };
  final zip = Archive();
  void add(String path, String value) =>
      zip.addFile(ArchiveFile.string(path, value));
  final names = rows.keys.toList();
  final types = <String, String>{
    'workbook.xml': 'spreadsheetml.sheet.main+xml',
    'drawings/drawing1.xml': 'drawing+xml',
  };
  add(
    '_rels/.rels',
    relationships([
      ['officeDocument', 'xl/workbook.xml'],
    ]),
  );
  add(
    'xl/workbook.xml',
    '<workbook xmlns="$ns" xmlns:r="$rel"><sheets>${[for (final (i, s) in names.indexed) '<sheet name="$s" sheetId="${i + 1}" r:id="rId${i + 1}"/>'].join()}</sheets></workbook>',
  );
  add(
    'xl/_rels/workbook.xml.rels',
    relationships([
      for (int i = 1; i <= names.length; i++)
        ['worksheet', 'worksheets/sheet$i.xml'],
    ]),
  );
  for (final (i, s) in names.indexed) {
    final f = 'worksheets/sheet${i + 1}.xml';
    types[f] = 'spreadsheetml.worksheet+xml';
    add('xl/$f', sheet(rows[s]!, drawing: i == 0));
  }
  add(
    'xl/worksheets/_rels/sheet1.xml.rels',
    relationships([
      ['drawing', '../drawings/drawing1.xml'],
    ]),
  );
  add(
    'xl/drawings/_rels/drawing1.xml.rels',
    relationships([
      for (int i = 1; i <= 3; i++) ['chart', '../charts/chart$i.xml'],
    ]),
  );
  String anchor(int i) =>
      '''<xdr:oneCellAnchor><xdr:from><xdr:col>0</xdr:col><xdr:colOff>0</xdr:colOff><xdr:row>${2 + 17 * i}</xdr:row><xdr:rowOff>0</xdr:rowOff></xdr:from><xdr:ext cx="6500000" cy="3000000"/><xdr:graphicFrame macro=""><xdr:nvGraphicFramePr><xdr:cNvPr id="${i + 1}" name="Chart ${i + 1}"/><xdr:cNvGraphicFramePr/></xdr:nvGraphicFramePr><xdr:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/></xdr:xfrm><a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/chart"><c:chart r:id="rId${i + 1}"/></a:graphicData></a:graphic></xdr:graphicFrame><xdr:clientData/></xdr:oneCellAnchor>''';
  add(
    'xl/drawings/drawing1.xml',
    '<xdr:wsDr xmlns:xdr="http://schemas.openxmlformats.org/drawingml/2006/spreadsheetDrawing" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:c="http://schemas.openxmlformats.org/drawingml/2006/chart" xmlns:r="$rel">${anchor(0)}${anchor(1)}${anchor(2)}</xdr:wsDr>',
  );
  for (int i = 1; i <= 3; i++) {
    types['charts/chart$i.xml'] = 'drawingml.chart+xml';
  }
  add(
    'xl/charts/chart1.xml',
    chart('line', 'Daily improvement (%)', 'Daily', 'B', dates, scores),
  );
  add(
    'xl/charts/chart2.xml',
    chart('pie', 'Task outcomes', 'Status', 'B', states, totals),
  );
  add(
    'xl/charts/chart3.xml',
    chart(
      'bar',
      'Completion by category (%)',
      'Categories',
      'B',
      groups,
      categories,
    ),
  );
  add(
    'fitness.json',
    jsonEncode({
      'version': 1,
      'data': raw,
      'checksum': sha256.convert(utf8.encode(raw)).toString(),
    }),
  );
  add(
    '[Content_Types].xml',
    '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Default Extension="json" ContentType="application/json"/>${[for (final e in types.entries) '<Override PartName="/xl/${e.key}" ContentType="application/vnd.openxmlformats-officedocument.${e.value}"/>'].join()}</Types>',
  );
  return ZipEncoder().encodeBytes(zip);
}

Map decodeBook(Uint8List bytes) {
  void check(bool ok) {
    if (!ok) throw const FormatException('Invalid J_Fitness backup');
  }

  final file = ZipDecoder().decodeBytes(bytes).findFile('fitness.json')!;
  check(file.size < 32000000);
  final pack = jsonDecode(utf8.decode(file.content));
  final String raw = pack['data'];
  check(
    pack['version'] == 1 &&
        sha256.convert(utf8.encode(raw)).toString() == pack['checksum'],
  );
  final Map db = jsonDecode(raw);
  check(
    db['alerts'] is bool &&
        db['notes'] is Map &&
        db['days'] is Map &&
        db['days'].isNotEmpty,
  );
  for (final k in ['email', 'name', 'model', 'url']) {
    check(db[k] == null || db[k] is String);
  }
  check(
    db['minimum'] == null ||
        db['minimum'] is int && db['minimum'] >= 5 && db['minimum'] <= 100,
  );
  for (final d in db['days'].keys) {
    check(day(DateTime.parse(d)) == d);
    for (final k in db['days'][d].keys) {
      if (k != 'tasks' && k != 'target') check(db['days'][d][k] is String);
    }
  }
  for (final l in [db['plan'], for (final d in db['days'].values) d['tasks']]) {
    check(l is List && l.isNotEmpty);
    for (final t in l) {
      check(
        t['name'] is String &&
            t['id'] is String &&
            t['must'] is bool &&
            t['time'] is int &&
            t['time'] >= 0 &&
            t['time'] < 1440 &&
            t['goal'] is int &&
            t['goal'] > 0 &&
            t['g'] is int &&
            t['g'] >= 0 &&
            t['g'] < 6,
      );
      check(states.contains(t['state'] ?? 'Pending'));
      for (final k in ['when', 'later', 'actual']) {
        check(t[k] == null || t[k] is int);
      }
      for (final k in ['note', 'book', 'pages', 'reason']) {
        check(t[k] == null || t[k] is String);
      }
    }
    score(l);
  }
  return db;
}
