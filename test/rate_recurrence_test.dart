import 'package:test/test.dart';
import 'package:nl_task_parser/nl_task_parser.dart';

import 'parser_test_utils.dart';

// now = Cuma 23 Ekim 2026 10:00.
//
// "N birimde M kez" oranları: "2 günde 1", "6 günde 2", "haftada 3",
// "ayda 2", "twice a week". Yazım yanlışları ve başka kurallarla çakışmalar.

void main() {
  group('oran: N günde M', () {
    test('tam bölünmeyen oran yuvarlanır, güven düşer', () {
      final exact = extractor.parse('6 günde 2 koşu', now: fridayTen);
      final rough = extractor.parse('5 günde 2 koşu', now: fridayTen);
      expect(rough.tasks.single.recurrence, 'FREQ=DAILY;INTERVAL=3');
      expect(rough.confidence, lessThan(exact.confidence));
    });

    test('günde 2 kez: her gün, düşük güven', () {
      final r = extractor.parse('günde 2 kez su iç', now: fridayTen);
      expect(r.tasks.single.recurrence, 'FREQ=DAILY');
      expect(r.tasks.single.title, 'su iç');
      expect(r.confidence, lessThan(0.95));
    });
  });

  test('ExtractedTask.recurrence boş değil (kamu API)', () {
    final t = const RuleExtractor().parse('6 günde 2 koşu', now: fridayTen);
    expect(t.tasks.single.recurrence, isNotNull);
  });
}
