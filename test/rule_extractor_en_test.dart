import 'package:test/test.dart';
import 'package:nl_task_parser/nl_task_parser.dart';

import 'parser_test_utils.dart';

// now = Friday 23 Oct 2026 10:00. This week: 19–25 Oct, next: 26 Oct–1 Nov.

void main() {
  group('EN spans', () {
    test('date + time', () {
      expect(spansOf('dentist tomorrow 3pm'), [
        ('tomorrow', SpanKind.date),
        ('3pm', SpanKind.time),
      ]);
    });
    test('deadline group + priority', () {
      expect(spansOf('submit report by friday 5pm !'), [
        ('by friday 5pm', SpanKind.deadline),
        ('!', SpanKind.priority),
      ]);
    });
    test('recurrence + time', () {
      expect(spansOf('standup every weekday 9:30'), [
        ('every weekday', SpanKind.recurrence),
        ('9:30', SpanKind.time),
      ]);
    });
    test('duration', () {
      expect(spansOf('read 90 min'), [('90 min', SpanKind.duration)]);
    });
  });

  group('EN confidence', () {
    test('clean > plain > missed date', () {
      final clean = one('dentist tomorrow 3pm').confidence;
      final plain = one('buy milk').confidence;
      final missed = one('meeting 31/02').confidence;
      expect(clean, greaterThan(plain));
      expect(plain, greaterThan(missed));
      expect(missed, lessThan(0.5));
    });
    test('conflicting dates', () {
      expect(one('tomorrow friday call').confidence, lessThan(0.6));
    });
    test('empty title', () {
      expect(one('tomorrow 3pm').confidence, lessThanOrEqualTo(0.4));
    });
  });
}
