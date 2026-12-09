import 'package:test/test.dart';
import 'package:nl_task_parser/nl_task_parser.dart';

import 'parser_test_utils.dart';

// now = Cuma 23 Ekim 2026 10:00. Bu hafta: 19–25 Ekim, gelecek: 26 Ekim–1 Kasım.

void main() {
  group('TR aralık konumları', () {
    test('yarın 15te', () {
      expect(spansOf("yarın 15'te diş hekimi"), [
        ('yarın', SpanKind.date),
        ("15'te", SpanKind.time),
      ]);
    });
    test('tekrar + saat', () {
      expect(spansOf('her salı ve perşembe 18:00 spor'), [
        ('her salı ve perşembe', SpanKind.recurrence),
        ('18:00', SpanKind.time),
      ]);
    });
    test('süre + son tarih + öncelik', () {
      expect(spansOf('tez taslağı 6 saat cumaya kadar !!'), [
        ('6 saat', SpanKind.duration),
        ('cumaya kadar', SpanKind.deadline),
        ('!!', SpanKind.priority),
      ]);
    });
    test('kesmeli gün adı', () {
      expect(spansOf("Perşembe'ye kadar ödev"), [
        ("Perşembe'ye kadar", SpanKind.deadline),
      ]);
    });
    test('Türkçe büyük harf konumları kaydırmaz', () {
      expect(spansOf('İŞ GÖRÜŞMESİ ÇARŞAMBA 14:00'), [
        ('ÇARŞAMBA', SpanKind.date),
        ('14:00', SpanKind.time),
      ]);
    });
    test('aralık tek parça', () {
      expect(spansOf('14.00–15.30 arası seminer'), [
        ('14.00–15.30 arası', SpanKind.time),
      ]);
    });
  });

  group('TR güven', () {
    test('temiz > düz yapılacak > tanınmamış tarih > boş başlık', () {
      final clean = one("yarın 15'te diş hekimi").confidence;
      final plain = one('kitap oku').confidence;
      final missed = one('toplantı 25:00').confidence;
      final empty = one("yarın 3'te").confidence;
      expect(clean, greaterThan(plain));
      expect(plain, greaterThan(missed));
      expect(clean, greaterThanOrEqualTo(0.9));
      expect(missed, lessThan(0.5));
      expect(empty, lessThanOrEqualTo(0.4));
    });
    test('çelişen tarihler düşük güven', () {
      expect(one('yarın cuma toplantı').confidence, lessThan(0.6));
    });
    test('çıplak sayı saat sayıldıysa güven biraz düşer', () {
      expect(
        one('yarın 15 toplantı').confidence,
        lessThan(one("yarın 15'te toplantı").confidence),
      );
    });
    test('geçersiz tarih tanınmaz, güven düşer', () {
      final t = one('31 şubat sınav');
      expect(t.start, isNull);
      expect(t.confidence, lessThan(0.5));
    });
    test('başlıkta kalan rakam güveni düşürür', () {
      expect(
        one('Fizik 101 ödevi yarın').confidence,
        lessThan(one('Fizik ödevi yarın').confidence),
      );
    });
  });

  // now = Cuma 23 Ekim 2026.
}
