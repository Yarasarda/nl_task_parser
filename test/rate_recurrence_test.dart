import 'package:test/test.dart';
import 'package:nl_task_parser/nl_task_parser.dart';

import 'parser_test_utils.dart';

// now = Cuma 23 Ekim 2026 10:00.
//
// "N birimde M kez" oranları: "2 günde 1", "6 günde 2", "haftada 3",
// "ayda 2", "twice a week". Yazım yanlışları ve başka kurallarla çakışmalar.

void main() {
  group('oran: N günde 1', () {
    runCases([
      Case('2 günde 1 x işi', title: 'x işi', rrule: 'FREQ=DAILY;INTERVAL=2'),
      Case(
        '2 günde 1 ilaç iç',
        title: 'ilaç iç',
        rrule: 'FREQ=DAILY;INTERVAL=2',
      ),
      Case('2 günde bir ilaç', title: 'ilaç', rrule: 'FREQ=DAILY;INTERVAL=2'),
      Case('iki günde bir ilaç', title: 'ilaç', rrule: 'FREQ=DAILY;INTERVAL=2'),
      Case('her 2 günde 1 koşu', title: 'koşu', rrule: 'FREQ=DAILY;INTERVAL=2'),
      Case('2 günde 1 kez koşu', title: 'koşu', rrule: 'FREQ=DAILY;INTERVAL=2'),
      Case(
        '2 günde bir kere koşu',
        title: 'koşu',
        rrule: 'FREQ=DAILY;INTERVAL=2',
      ),
      Case(
        '2 günde 1 defa koşu',
        title: 'koşu',
        rrule: 'FREQ=DAILY;INTERVAL=2',
      ),
      Case(
        '2 günde 1 sefer koşu',
        title: 'koşu',
        rrule: 'FREQ=DAILY;INTERVAL=2',
      ),
      Case('3 haftada 1 saç', title: 'saç', rrule: 'FREQ=WEEKLY;INTERVAL=3'),
      Case(
        '6 ayda 1 diş kontrolü',
        title: 'diş kontrolü',
        rrule: 'FREQ=MONTHLY;INTERVAL=6',
      ),
      Case('haftada 1 çamaşır', title: 'çamaşır', rrule: 'FREQ=WEEKLY'),
      Case('ayda 1 fatura', title: 'fatura', rrule: 'FREQ=MONTHLY'),
      Case('yılda 1 muayene', title: 'muayene', rrule: 'FREQ=YEARLY'),
      Case('senede 1 muayene', title: 'muayene', rrule: 'FREQ=YEARLY'),
      Case('günde 1 vitamin', title: 'vitamin', rrule: 'FREQ=DAILY'),
    ]);
  });

  group('oran: N günde M', () {
    runCases([
      Case('6 günde 2 koşu', title: 'koşu', rrule: 'FREQ=DAILY;INTERVAL=3'),
      Case('6 günde 2 kez koşu', title: 'koşu', rrule: 'FREQ=DAILY;INTERVAL=3'),
      Case(
        'altı günde iki koşu',
        title: 'koşu',
        rrule: 'FREQ=DAILY;INTERVAL=3',
      ),
      Case(
        '10 günde 5 kez esneme',
        title: 'esneme',
        rrule: 'FREQ=DAILY;INTERVAL=2',
      ),
      Case(
        'haftada 3 spor',
        title: 'spor',
        rrule: 'FREQ=WEEKLY;BYDAY=MO,WE,FR',
      ),
      Case(
        'haftada 3 gün spor',
        title: 'spor',
        rrule: 'FREQ=WEEKLY;BYDAY=MO,WE,FR',
      ),
      Case(
        'haftada 2 kere yüzme',
        title: 'yüzme',
        rrule: 'FREQ=WEEKLY;BYDAY=MO,TH',
      ),
      Case(
        'haftada 5 gün yürüyüş',
        title: 'yürüyüş',
        rrule: 'FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR',
      ),
      Case('haftada 7 gün kitap', title: 'kitap', rrule: 'FREQ=DAILY'),
      Case('2 haftada 2 kez toplantı', title: 'toplantı', rrule: 'FREQ=WEEKLY'),
      Case(
        '4 haftada 2 kez toplantı',
        title: 'toplantı',
        rrule: 'FREQ=WEEKLY;INTERVAL=2',
      ),
      Case(
        'ayda 2 temizlik',
        title: 'temizlik',
        rrule: 'FREQ=MONTHLY;BYMONTHDAY=1,15',
      ),
      Case(
        'ayda 3 kez kontrol',
        title: 'kontrol',
        rrule: 'FREQ=MONTHLY;BYMONTHDAY=1,11,21',
      ),
      Case('6 ayda 2 bakım', title: 'bakım', rrule: 'FREQ=MONTHLY;INTERVAL=3'),
      Case('yılda 4 bakım', title: 'bakım', rrule: 'FREQ=MONTHLY;INTERVAL=3'),
      Case(
        'yılda 2 kez muayene',
        title: 'muayene',
        rrule: 'FREQ=MONTHLY;INTERVAL=6',
      ),
    ]);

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

  group('oran: yazım çeşitleri ve yanlışları', () {
    runCases([
      Case('2 güne 1 koşu', title: 'koşu', rrule: 'FREQ=DAILY;INTERVAL=2'),
      Case('2 güne bir koşu', title: 'koşu', rrule: 'FREQ=DAILY;INTERVAL=2'),
      Case('2 gunde 1 kosu', title: 'kosu', rrule: 'FREQ=DAILY;INTERVAL=2'),
      Case('2günde 1 koşu', title: 'koşu', rrule: 'FREQ=DAILY;INTERVAL=2'),
      Case('2 günde1 koşu', title: 'koşu', rrule: 'FREQ=DAILY;INTERVAL=2'),
      Case('2 gün de 1 koşu', title: 'koşu', rrule: 'FREQ=DAILY;INTERVAL=2'),
      Case('2 günde bi koşu', title: 'koşu', rrule: 'FREQ=DAILY;INTERVAL=2'),
      Case('2 GÜNDE 1 Koşu', title: 'Koşu', rrule: 'FREQ=DAILY;INTERVAL=2'),
      Case('2 gün arayla koşu', title: 'koşu', rrule: 'FREQ=DAILY;INTERVAL=2'),
      Case(
        'iki gün arayla koşu',
        title: 'koşu',
        rrule: 'FREQ=DAILY;INTERVAL=2',
      ),
      Case(
        '3 günlük aralarla sulama',
        title: 'sulama',
        rrule: 'FREQ=DAILY;INTERVAL=3',
      ),
      Case(
        '2 hafta arayla toplantı',
        title: 'toplantı',
        rrule: 'FREQ=WEEKLY;INTERVAL=2',
      ),
    ]);
  });

  group('oran: başka kurallarla çakışma', () {
    runCases([
      // Süre: "1 saat" süreye kalır, aralık alınır.
      Case(
        '2 günde 1 saat ders çalış',
        title: 'ders çalış',
        rrule: 'FREQ=DAILY;INTERVAL=2',
        estimate: const Duration(hours: 1),
      ),
      Case(
        '2 günde bir saat ders',
        title: 'ders',
        rrule: 'FREQ=DAILY;INTERVAL=2',
        estimate: const Duration(hours: 1),
      ),
      // Saat: "15te" saat olarak kalır.
      Case(
        '2 günde 1 15te koşu',
        title: 'koşu',
        rrule: 'FREQ=DAILY;INTERVAL=2',
        start: dt(2026, 10, 23, 15),
      ),
      Case(
        "2 günde 1 saat 18:00'de koşu",
        title: 'koşu',
        rrule: 'FREQ=DAILY;INTERVAL=2',
        start: dt(2026, 10, 23, 18),
      ),
      Case(
        '2 günde 1 koşu yarın 18:00',
        title: 'koşu',
        rrule: 'FREQ=DAILY;INTERVAL=2',
        start: dt(2026, 10, 24, 18),
      ),
      // Gün adı: aralık + gün birleşir.
      Case(
        '2 haftada 1 toplantı pazartesi',
        title: 'toplantı',
        rrule: 'FREQ=WEEKLY;INTERVAL=2;BYDAY=MO',
      ),
      // Ölçü: tekrar değil.
      Case('3 ayda 2 kilo ver', rrule: null),
      Case('2 haftada 5 km koşu', rrule: null),
      // "haftaya" tekrar değil, gelecek hafta.
      Case(
        "haftaya 1'de toplantı",
        title: 'toplantı',
        rrule: null,
        start: dt(2026, 10, 26, 13),
      ),
      // Ay günü kuralı bozulmaz.
      Case(
        'her ayın 1i fatura',
        title: 'fatura',
        rrule: 'FREQ=MONTHLY;BYMONTHDAY=1',
      ),
      Case(
        'her ayın 2si kira',
        title: 'kira',
        rrule: 'FREQ=MONTHLY;BYMONTHDAY=2',
      ),
      // Örnek cümle listesinde bulundu: tarih + "saat 14", süre değil.
      Case(
        '12.11 saat 14 randevu',
        title: 'randevu',
        start: dt(2026, 11, 12, 14),
        estimate: null,
      ),
      Case(
        '1,5 saat ders',
        title: 'ders',
        estimate: const Duration(minutes: 90),
      ),
      // Yalın "2 günde" (süre içinde): tekrar değil.
      Case('2 günde bitir rapor', rrule: null),
    ]);
  });

  group('rate: English', () {
    runCases([
      Case('twice a week gym', title: 'gym', rrule: 'FREQ=WEEKLY;BYDAY=MO,TH'),
      Case(
        '3 times a week gym',
        title: 'gym',
        rrule: 'FREQ=WEEKLY;BYDAY=MO,WE,FR',
      ),
      Case(
        'three times a week gym',
        title: 'gym',
        rrule: 'FREQ=WEEKLY;BYDAY=MO,WE,FR',
      ),
      Case('3x a week gym', title: 'gym', rrule: 'FREQ=WEEKLY;BYDAY=MO,WE,FR'),
      Case(
        'once every 3 days water plants',
        title: 'water plants',
        rrule: 'FREQ=DAILY;INTERVAL=3',
      ),
      Case(
        '2 times every 6 days stretch',
        title: 'stretch',
        rrule: 'FREQ=DAILY;INTERVAL=3',
      ),
      Case(
        'twice a month review',
        title: 'review',
        rrule: 'FREQ=MONTHLY;BYMONTHDAY=1,15',
      ),
      Case(
        'every second day run',
        title: 'run',
        rrule: 'FREQ=DAILY;INTERVAL=2',
      ),
      Case('every 2nd day run', title: 'run', rrule: 'FREQ=DAILY;INTERVAL=2'),
      Case(
        'every third week sync',
        title: 'sync',
        rrule: 'FREQ=WEEKLY;INTERVAL=3',
      ),
      Case(
        'every 2nd of the month rent',
        title: 'rent',
        rrule: 'FREQ=MONTHLY;BYMONTHDAY=2',
      ),
    ]);
  });

  test('ExtractedTask.recurrence boş değil (kamu API)', () {
    final t = const RuleExtractor().parse('6 günde 2 koşu', now: fridayTen);
    expect(t.tasks.single.recurrence, isNotNull);
  });
}
