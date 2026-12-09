// Try the parser on your own sentences.
//
//   dart run example/try_it.dart "yarın 15'te dişçi"      one sentence, detailed
//   dart run example/try_it.dart -f example/sentences/tr.txt   a file, one line each
//   dart run example/try_it.dart                          interactive (empty line quits)
//
// Options:
//   --now 2026-10-23T10:00   reference time (default: now). Relative words
//                            like "yarın" / "tomorrow" are resolved against it.
//   --table                  one compact line per sentence (default for -f)
//   --detail                 field-by-field output (default for one sentence)
//
// In a sentence file, empty lines and lines starting with `#` are skipped.
import 'dart:io';

import 'package:nl_task_parser/nl_task_parser.dart';

void main(List<String> args) {
  var now = DateTime.now();
  String? file;
  bool? table;
  final sentences = <String>[];

  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--now':
        now = DateTime.parse(args[++i]);
      case '-f' || '--file':
        file = args[++i];
      case '--table':
        table = true;
      case '--detail':
        table = false;
      case '-h' || '--help':
        stdout.writeln(_help);
        return;
      default:
        sentences.add(args[i]);
    }
  }

  const parser = RuleExtractor();
  void run(String line, bool asTable) {
    final r = parser.parse(line, now: now);
    asTable ? _row(line, r) : _detail(line, r);
  }

  stdout.writeln('now: ${_dt(now)}\n');

  if (file != null) {
    var afterBlank = false;
    for (final line in File(file).readAsLinesSync()) {
      final t = line.trim();
      if (t.isEmpty || t.startsWith('#')) {
        // A comment right after an empty line is a section heading.
        if (t.startsWith('#') && afterBlank && (table ?? true)) {
          stdout.writeln('\n$t');
        }
        afterBlank = t.isEmpty;
        continue;
      }
      afterBlank = false;
      run(t, table ?? true);
    }
    return;
  }

  if (sentences.isNotEmpty) {
    for (final s in sentences) {
      run(s, table ?? false);
    }
    return;
  }

  stdout.writeln('Type a sentence (empty line quits).');
  while (true) {
    stdout.write('> ');
    final line = stdin.readLineSync();
    if (line == null || line.trim().isEmpty) break;
    run(line.trim(), table ?? false);
  }
}

const _help = '''
Usage:
  dart run example/try_it.dart "sentence" ["sentence" ...]
  dart run example/try_it.dart -f example/sentences/tr.txt
  dart run example/try_it.dart            (interactive)
Options: --now 2026-10-23T10:00  --table  --detail''';

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _two(int n) => n.toString().padLeft(2, '0');

String _dt(DateTime d) =>
    '${d.year}-${_two(d.month)}-${_two(d.day)} '
    '${['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d.weekday - 1]} '
    '${_two(d.hour)}:${_two(d.minute)}';

String _dur(Duration d) {
  final h = d.inHours, m = d.inMinutes.remainder(60);
  return h == 0 ? '${m}m' : (m == 0 ? '${h}h' : '${h}h${m}m');
}

/// The sentence with recognised parts in brackets: [yarın]date [15'te]time dişçi
String _marked(String line, ExtractedTask t) {
  final spans = [...t.spans]..sort((a, b) => a.start.compareTo(b.start));
  final b = StringBuffer();
  var at = 0;
  for (final s in spans) {
    if (s.start < at) continue;
    b.write(line.substring(at, s.start));
    b.write('[${line.substring(s.start, s.end)}]${s.kind.name}');
    if (s.corrected) b.write('*');
    at = s.end;
  }
  b.write(line.substring(at));
  return b.toString();
}

void _detail(String line, ExtractionResult r) {
  stdout.writeln('"$line"');
  if (r.tasks.isEmpty) {
    stdout.writeln('  (no task)\n');
    return;
  }
  for (final t in r.tasks) {
    void f(String k, Object? v) {
      if (v != null) stdout.writeln('  ${k.padRight(11)} $v');
    }

    f('marked', _marked(line, t));
    f('title', t.title);
    f('start', t.start == null ? null : _dt(t.start!));
    f('end', t.end == null ? null : _dt(t.end!));
    f('allDay', t.allDay ? true : null);
    f('duration', t.duration == null ? null : _dur(t.duration!));
    f('estimate', t.estimate == null ? null : _dur(t.estimate!));
    f('deadline', t.deadline == null ? null : _dt(t.deadline!));
    f('notBefore', t.notBefore == null ? null : _dt(t.notBefore!));
    f('recurrence', t.recurrence);
    f('priority', t.priority > 0 ? t.priority : null);
    f('subtasks', t.subtasks.isEmpty ? null : t.subtasks.join(' | '));
  }
  f2(String k, Object v) => stdout.writeln('  ${k.padRight(11)} $v');
  f2('confidence', r.confidence.toStringAsFixed(2));
  stdout.writeln();
}

void _row(String line, ExtractionResult r) {
  final t = r.tasks.isEmpty ? null : r.tasks.first;
  final parts = <String>[
    if (t == null) '(no task)' else 'title="${t.title}"',
    if (t?.start != null) 'start=${_dt(t!.start!)}',
    if (t?.end != null)
      t!.start != null && _sameDay(t.start!, t.end!)
          ? 'end=${_two(t.end!.hour)}:${_two(t.end!.minute)}'
          : 'end=${_dt(t.end!)}',
    if (t?.allDay ?? false) 'allDay',
    if (t?.estimate != null) 'est=${_dur(t!.estimate!)}',
    if (t?.deadline != null) 'due=${_dt(t!.deadline!)}',
    if (t?.notBefore != null) 'from=${_dt(t!.notBefore!)}',
    if (t?.recurrence != null) t!.recurrence!,
    if ((t?.priority ?? 0) > 0) 'p${t!.priority}',
    if (r.tasks.length > 1) '+${r.tasks.length - 1} more',
    'c=${r.confidence.toStringAsFixed(2)}',
  ];
  stdout.writeln('${line.padRight(38)} → ${parts.join('  ')}');
}
