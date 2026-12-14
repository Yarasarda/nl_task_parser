// Düzenli ifadeler ham dizgelerden birleştirilir.
// ignore_for_file: prefer_interpolation_to_compose_strings

import 'model.dart';
import 'lexicon.dart';
import 'tokens.dart';

typedef TokBuilder = Tok? Function(RegExpMatch m, Lang lang);

/// Katlanmış metin üzerinde çalışan tek kural. Kurallar [rules] sırasıyla
/// denenir; önce gelen kural aralığı sahiplenir.
class Rule {
  Rule(String pattern, this.build) : re = RegExp(pattern);

  final RegExp re;
  final TokBuilder build;
}

// --- Ortak parçalar -------------------------------------------------------

/// Sayıdan sonra Türkçe hal ekleri: 15'te, 9da, 14'ten, 16'ya, 5'e.
const _numSuf = r"(?:'?(?:dan|den|tan|ten|da|de|ta|te|ya|ye|a|e))?";
const _wdSuf =
    r"(?:'?(?:ndan|nden|dan|den|nda|nde|nin|ya|ye|yi|yu|da|de|ta|te|a|e|i|u))?";
const _monSuf = r"(?:'?(?:dan|den|tan|ten|nin|in|un|ta|te|da|de|ya|ye|a|e|i))?";
const _ordSuf =
    r"(?:st|nd|rd|th|'?(?:sinde|sinda|sunde|sunda|inde|inda|unde|unda|nde|nda|"
    r'si|su|i|u|inci|unci|nci|ncu))?';
const _approx =
    r"(?:\s+(?:gibi|civari|civarinda|sularinda)(?![a-z]))?"
    r"(?:\s*o'?clock(?![a-z]))?";
const _end = r"(?![a-z\d])";

/// Ay günü sayısından sonra gelen ekler (katlanmış: ı→i, ü→u). İyelik
/// (1i, 6sı, 10u), iyelik + hal (1inde, 6sında, 10una, 15ini, 1inden) ya da
/// yalın hal (1de, 10da, 5te, 1ne). Kesme, nokta ya da tek boşluk olabilir:
/// 15'ini, 1.inde, 27 sinde.
const _domSuf =
    r"(?:[.']?\s?(?:s?[iu](?:n(?:den|dan|de|da|e|a|i|u))?|"
    r'n(?:de|da|e|a)|[dt][ae]))?';

/// Yazıyla ay günü, iyelikli: biri, ikisi, on beşi, onbeşinde, yirmisi.
const _domWord =
    r'(?:(?:on|yirmi|otuz)\s?)?(?:biri|ikisi|ucu|dordu|besi|altisi|yedisi|'
    r'sekizi|dokuzu)(?:n(?:den|dan|de|da|e|a|i|u))?|'
    r'(?:onu|yirmisi|otuzu)(?:n(?:den|dan|de|da|e|a|i|u))?';

/// Tek ay günü: rakam + ek ya da yazıyla.
const _dom = r'(?:\d{1,2}' + _domSuf + '|' + _domWord + ')' + _end;

/// Bir ya da birkaç ay günü: "1 ve 15inde", "1'i, 10'u ve 20'si".
const _domList = _dom + r'(?:\s*(?:,|ve)\s*' + _dom + ')*';

final RegExp _domScan = RegExp(r'\d{1,2}|' + _domWord);

const _domUnits = {
  'bir': 1,
  'iki': 2,
  'uc': 3,
  'dord': 4,
  'bes': 5,
  'alti': 6,
  'yedi': 7,
  'sekiz': 8,
  'dokuz': 9,
};

/// "onbesinde" → 15, "yirmisi" → 20, "12" → 12. Geçersizse null.
int? _domValue(String raw) {
  final n = int.tryParse(raw);
  if (n != null) return n >= 1 && n <= 31 ? n : null;
  var w = raw.replaceAll(' ', '');
  var v = 0;
  for (final (t, tv) in const [('otuz', 30), ('yirmi', 20), ('on', 10)]) {
    if (w.startsWith(t)) {
      v = tv;
      w = w.substring(t.length);
      break;
    }
  }
  for (final e in _domUnits.entries) {
    if (w.startsWith(e.key)) {
      v += e.value;
      break;
    }
  }
  return v >= 1 && v <= 31 ? v : null;
}

/// Eşleşmedeki bütün ay günleri (sırayla, tekrarsız).
List<int>? _domValues(String text) {
  final out = <int>[];
  for (final m in _domScan.allMatches(text)) {
    final v = _domValue(m[0]!);
    if (v == null) return null;
    if (!out.contains(v)) out.add(v);
  }
  return out.isEmpty ? null : out;
}

String _t(String p) =>
    r'(?<' +
    p +
    r'h>\d{1,2})(?:[:.](?<' +
    p +
    r'm>\d{2}))?' +
    r'(?:\s*(?<' +
    p +
    r'p>[ap])\.?m\b\.?)?';

final String _units =
    r'(?:gun|gunluk|hafta|ay|yil|saat|sa|dk|dakika|kisi|'
        r'tane|adet|sayfa|soru|km|kg|days?|weeks?|months?|hours?|hrs?|mins?|'
        r'minutes?|people|pages?|' +
    monthAlt +
    r')(?![a-z])';

final String _wdAny = '(?:$wdFullAlt|$wdAbbrAlt)';
final RegExp _wdScan = RegExp(
  '(?<![a-z])($wdFullAlt|$wdAbbrAlt|$wdTrShortAlt)(?:lari|leri|s)?(?![a-z])',
);
final RegExp _firstDigit = RegExp(r'\d');
final RegExp _spaces = RegExp(r'\s+');
final RegExp _ordinal = RegExp(r'\d(?:st|nd|rd|th)');
final RegExp _betweenAfter = RegExp(r'^\s+(?:arasi|arasinda|between)(?![a-z])');
final RegExp _timeAfter = RegExp(
  r'^\s+(?:saat\s+)?\d{1,2}(?:[:.]\d{2}|\s*[ap]\.?m)?(?![\d])',
);

// --- Yardımcılar ----------------------------------------------------------

RawTime? _rawTime(RegExpMatch m, String p, {DayPart? dp}) {
  final hs = m.namedGroup('${p}h');
  if (hs == null) return null;
  final h = int.parse(hs);
  final ms = m.namedGroup('${p}m');
  final mi = ms == null ? 0 : int.parse(ms);
  final mer = m.namedGroup('${p}p');
  if (mi > 59) return null;
  if (mer != null) {
    if (h < 1 || h > 12) return null;
  } else if (h > 23) {
    return null;
  }
  final literal =
      mer == null && (h == 0 || h >= 13 || (hs.length == 2 && hs[0] == '0'));
  return RawTime(h, minute: mi, meridiem: mer, literal: literal, dayPart: dp);
}

RawTime _hourOnly(String hs, {DayPart? dp}) {
  final h = int.parse(hs);
  return RawTime(
    h,
    literal: h == 0 || h >= 13 || (hs.length == 2 && hs[0] == '0'),
    dayPart: dp,
  );
}

Tok _tok(RegExpMatch m, SpanKind kind) => Tok(m.start, m.end, kind);

Tok _recurTok(RegExpMatch m, Recur r, {DayPart? dp, double penalty = 0}) =>
    _tok(m, SpanKind.recurrence)
      ..recur = r
      ..dayPart = dp
      ..penalty = penalty;

List<int> _weekdaysIn(String s) => [
  for (final w in _wdScan.allMatches(s)) weekdayOf(w[1]!)!,
];

int? _year(String? y) {
  if (y == null) return null;
  final v = int.parse(y);
  return v < 100 ? 2000 + v : v;
}

Tok? _dateTok(RegExpMatch m, int? month, int day, int? year) {
  if (month == null || month < 1 || month > 12 || day < 1 || day > 31) {
    return null;
  }
  // Yılsız 29 Şubat'a izin ver: artık yılla doğrula.
  final check = DateTime(year ?? 2028, month + 1, 0).day;
  if (day > check) return null;
  return _tok(m, SpanKind.date)..date = AbsoluteDate(month, day, year);
}

Tok? _durationTok(RegExpMatch m, int minutes) {
  if (minutes <= 0 || minutes > 24 * 60 * 14) return null;
  final d = Duration(minutes: minutes);
  final relative = m.namedGroup('in') != null || m.namedGroup('later') != null;
  if (relative) return _tok(m, SpanKind.time)..fromNow = d;
  return _tok(m, SpanKind.duration)..duration = d;
}

double? _decimal(String? s) =>
    s == null ? null : double.tryParse(s.replaceAll(',', '.'));

Recur? _intervalRecur(String? n, String unit) {
  final count = n == null || n == 'other' ? 2 : numberOf(n);
  if (count == null || count < 1) return null;
  final u =
      unit.startsWith('gun') || unit.startsWith('day')
          ? 'DAILY'
          : unit.startsWith('hafta') || unit.startsWith('week')
          ? 'WEEKLY'
          : unit.startsWith('ay') || unit.startsWith('month')
          ? 'MONTHLY'
          : 'YEARLY';
  return Recur(u, interval: count);
}

/// "N birimde M kez" oranını tekrara çevirir: 2 günde 1 → 2 günde bir,
/// 6 günde 2 → 3 günde bir, haftada 3 → Pzt/Çar/Cum, ayda 2 → 1'i ve 15'i,
/// yılda 4 → 3 ayda bir. Tam bölünmeyen oran ("5 günde 2") en yakın gün
/// aralığına yuvarlanır; [Tok.penalty] ile güven düşer.
({Recur recur, double penalty})? _rateRecur(int n, String unit, int m) {
  if (n < 1 || m < 1 || n > 99 || m > 31) return null;
  final u =
      unit.startsWith('gun') || unit.startsWith('day')
          ? 'gun'
          : unit.startsWith('hafta') || unit.startsWith('week')
          ? 'hafta'
          : unit.startsWith('ay') || unit.startsWith('month')
          ? 'ay'
          : 'yil';
  ({Recur recur, double penalty}) days(int total) {
    if (total % m == 0) {
      final d = total ~/ m;
      if (d % 7 == 0 && u != 'gun') {
        return (recur: Recur('WEEKLY', interval: d ~/ 7), penalty: 0);
      }
      return (recur: Recur('DAILY', interval: d), penalty: 0);
    }
    final d = (total / m).round().clamp(1, 366);
    return (recur: Recur('DAILY', interval: d), penalty: 0.15);
  }

  switch (u) {
    case 'gun':
      // "günde 2 kez": gün içi sıklık RRULE'da yok; her gün, düşük güven.
      if (m > n) return (recur: Recur('DAILY'), penalty: 0.15);
      return days(n);
    case 'hafta':
      if (m == 1) return (recur: Recur('WEEKLY', interval: n), penalty: 0);
      if (n == 1 && m >= 7) return (recur: Recur('DAILY'), penalty: 0);
      if (n == 1) {
        const spread = {
          2: [1, 4],
          3: [1, 3, 5],
          4: [1, 2, 4, 5],
          5: [1, 2, 3, 4, 5],
          6: [1, 2, 3, 4, 5, 6],
        };
        return (recur: Recur('WEEKLY', byDay: spread[m]!), penalty: 0.05);
      }
      return days(7 * n);
    case 'ay':
      if (m == 1) return (recur: Recur('MONTHLY', interval: n), penalty: 0);
      if (n == 1 && m <= 4) {
        const spread = {
          2: [1, 15],
          3: [1, 11, 21],
          4: [1, 8, 15, 22],
        };
        return (
          recur: Recur('MONTHLY', byMonthDays: spread[m]!),
          penalty: 0.05,
        );
      }
      if (n % m == 0) {
        return (recur: Recur('MONTHLY', interval: n ~/ m), penalty: 0);
      }
      return days(30 * n);
    default:
      if (m == 1) return (recur: Recur('YEARLY', interval: n), penalty: 0);
      if ((12 * n) % m == 0) {
        return (recur: Recur('MONTHLY', interval: 12 * n ~/ m), penalty: 0);
      }
      return days(365 * n);
  }
}

int? _countOf(String? s) {
  if (s == null) return 1;
  final t = s.replaceAll(RegExp(r'\s*(?:x|times)$'), '').trim();
  return switch (t) {
    'bi' || 'once' => 1,
    'twice' => 2,
    'thrice' => 3,
    'other' || 'second' || '2nd' => 2,
    'third' || '3rd' => 3,
    'fourth' || '4th' => 4,
    'fifth' || '5th' => 5,
    _ => numberOf(t),
  };
}

// --- Kurucular ------------------------------------------------------------

Tok? _range(RegExpMatch m, Lang lang, {bool strong = false}) {
  final s = _rawTime(m, 's');
  final e = _rawTime(m, 'e');
  if (s == null || e == null) return null;
  if (strong &&
      m.namedGroup('sm') == null &&
      m.namedGroup('em') == null &&
      m.namedGroup('sp') == null &&
      m.namedGroup('ep') == null) {
    return null;
  }
  if (s.hour == e.hour && s.minute == e.minute && s.meridiem == e.meridiem) {
    return null;
  }
  return _tok(m, SpanKind.time)
    ..time = s
    ..endTime = e;
}

Tok? _clock(RegExpMatch m, Lang lang) {
  final t = _rawTime(m, '');
  if (t == null) return null;
  final tok = _tok(m, SpanKind.time)..time = t;
  // Türkçede "at" bir sözcüktür ("çöpü at 9'da"): parçaya katma.
  if (m.namedGroup('pre') == 'at' && lang == Lang.tr) {
    tok.start = m.start + m[0]!.indexOf(_firstDigit);
  }
  return tok;
}

Tok? _weekday(RegExpMatch m, Lang lang) {
  final mod = m.namedGroup('mod')?.replaceAll(_spaces, ' ');
  final abbr = m.namedGroup('ab');
  // İngilizce kısaltma ("sat", "sun") Türkçe cümlede gün sayılmaz; Türkçe
  // kısa günler zaten yalnızca ardından saat gelince eşleşir.
  if (abbr != null && isEnAbbr(abbr) && lang != Lang.en && mod == null) {
    return null;
  }
  final wd = weekdayOf(m.namedGroup('wd') ?? abbr!)!;
  WeekdayMode mode;
  if (m.namedGroup('nw') != null) {
    mode = WeekdayMode.nextWeek;
  } else {
    switch (mod) {
      case null:
        mode = WeekdayMode.bare;
      case 'bu' || 'this':
        mode = WeekdayMode.thisWeek;
      case 'gelecek' || 'onumuzdeki' || 'next' || 'coming':
        mode = WeekdayMode.nextStrict;
      default:
        mode = WeekdayMode.nextWeek;
    }
  }
  return _tok(m, SpanKind.date)..date = WeekdayDate(wd, mode);
}

Tok? _dayPartTime(RegExpMatch m, Lang lang) {
  final word = m.namedGroup('dp')!;
  final dp = dayPartOf(word);
  if (dp == null) return null;
  final t = _rawTime(m, '', dp: dp);
  if (t == null) return null;
  final tok =
      _tok(m, SpanKind.time)
        ..time = t
        ..dayPart = dp;
  if (m.namedGroup('this') != null || word == 'tonight') {
    tok.date = const RelativeDays(0);
  }
  return tok;
}

// --- Kural tablosu --------------------------------------------------------

final List<Rule> rules = [
  // Pencere: "bu hafta içinde", "bu ay içinde", "ay boyunca", "ocak boyunca".
  Rule(
    r'\b(?:(?<w>(?:bu\s+)?hafta\s?icinde|bu\s+hafta\s+boyunca)|'
            r'(?<m>(?:bu\s+)?ay\s+icinde|(?:bu\s+)?ay\s+boyunca)|'
            r'(?<mo>' +
        trMonthAlt +
        r')(?:\s+ayi)?\s+(?:boyunca|icinde))(?![a-z])',
    (m, lang) {
      final tok = _tok(m, SpanKind.date)..rangeEvent = false;
      final mo = m.namedGroup('mo');
      if (m.namedGroup('w') != null) {
        tok
          ..date = const RelativeDays(0)
          ..rangeEnd = const WeekdayDate(7, WeekdayMode.thisWeek);
      } else if (mo != null) {
        final month = monthOf(mo);
        if (month == null) return null;
        tok
          ..date = MonthStartDate(month)
          ..rangeEnd = const MonthEndDate();
      } else {
        tok
          ..date = const RelativeDays(0)
          ..rangeEnd = const MonthEndDate();
      }
      return tok;
    },
  ),
  // Ay içi aralık: "ayın 1i ile 15i arasında", "her ayın 1-15 arası",
  // "ayın 1'inden 15'ine kadar". "her" varsa aylık tekrar.
  Rule(
    r'\b(?<her>her\s+)?ayin\s+(?<a>' +
        _dom +
        r')\s*(?<c>[-–]|ile|ve(?=\s*\S+\s+arasi))?\s*(?<b>' +
        _dom +
        ')',
    (m, lang) {
      final a = m.namedGroup('a')!;
      if (m.namedGroup('c') == null &&
          !RegExp(r'(?:den|dan|ten|tan)$').hasMatch(a)) {
        return null;
      }
      final d1 = _domValue(_domScan.firstMatch(a)![0]!);
      final d2 = _domValue(_domScan.firstMatch(m.namedGroup('b')!)![0]!);
      if (d1 == null || d2 == null || d2 <= d1) return null;
      // Ay içi gün aralığı bir iş penceresidir (fatura, aidat); etkinlik
      // sözcüğü varsa birleştirici yine bant yapar.
      final tok =
          _tok(m, SpanKind.date)
            ..date = DayOfMonthDate(d1)
            ..rangeEnd = DayOfMonthDate(d2)
            ..rangeEvent = false;
      if (m.namedGroup('her') != null) {
        tok
          ..kind = SpanKind.recurrence
          ..recur = Recur('MONTHLY', byMonthDays: [d1]);
      }
      return tok;
    },
  ),
  // Kompakt gün aralığı: "15-20 aralık", "15–20 aralık'ta", "dec 15-20".
  Rule(
    r'(?<![\d.:/])(?<d1>\d{1,2})' +
        _ordSuf +
        r'\s*[-–]\s*(?<d2>\d{1,2})' +
        _ordSuf +
        r'\s*(?:of\s+)?(?<mo>' +
        monthAlt +
        r')\.?' +
        _monSuf +
        _end,
    (m, lang) => _compactRange(m),
  ),
  Rule(
    r'\b(?<mo>' +
        enMonthAlt +
        r')\.?\s+(?<d1>\d{1,2})(?:st|nd|rd|th)?\s*[-–]\s*(?<d2>\d{1,2})'
            r'(?:st|nd|rd|th)?' +
        _end,
    (m, lang) => _compactRange(m),
  ),
  // Tekrar: hafta içi.
  Rule(r'\b(?:her\s+hafta\s?ici(?:\s+(?:her\s+)?gun(?:u|ler)?)?|'
      r'hafta\s?ici\s+her\s+gun|hafta\s?icleri|hafta\s?ici(?!nde)|'
      r'(?:every|each)\s+weekday|(?:on\s+)?weekdays|'
      r'monday\s+(?:to|through|thru|-)\s+friday|mon\s*-\s*fri|'
      r'pazartesi(?:den)?\s*(?:-|ile)\s*cuma(?:ya)?(?:\s+arasi)?'
      r'(?:\s+her\s+gun)?)(?![a-z])', (m, lang) {
    final text = m[0]!.replaceAll(_spaces, ' ');
    final alone = text == 'hafta ici' || text == 'haftaici';
    return _recurTok(
      m,
      Recur('WEEKLY', byDay: [1, 2, 3, 4, 5]),
      penalty: alone ? 0.1 : 0,
    );
  }),
  // Tekrar: hafta sonları.
  Rule(
    r'\b(?:her\s+hafta\s?sonu|hafta\s?sonlari|(?:every|each)\s+weekend|'
    r'(?:on\s+)?weekends)(?![a-z])',
    (m, lang) => _recurTok(m, Recur('WEEKLY', byDay: [6, 7])),
  ),
  // Tekrar: oran. "2 günde 1", "6 günde 2 kez", "haftada 3 gün", "ayda 2",
  // "2 güne bir", "her 3 haftada 1 defa", "yılda 4 kere". Ardından süre birimi
  // gelirse ("2 günde 1 saat ders") sayı süreye kalır, yalnız aralık alınır;
  // ölçü birimi gelirse ("3 ayda 2 kilo ver") tekrar sayılmaz.
  Rule(
    r'\b(?:her\s+)?(?:(?<n>\d{1,2}|' +
        trNumAlt +
        r')\s*)?(?<u>gun|hafta|ay|yil|sene)(?:\s?(?:da|de|ta|te)|(?<=gun)e)'
            r'\s*(?<m>\d{1,2}|' +
        trNumAlt +
        r'|bi)(?:\s*(?:kez|kere|defa|sefer|gun|gunu))?'
            r"(?![a-z\d'’:.,])"
            r'(?!\s*(?:saat(?!\s*\d{1,2}[:.]\d)|sa|dk|dakika|dak|bucuk|kilo|kg|km|gr|gram|litre|'
            r'lt|metre|tl|lira|dolar|euro|bin|milyon|yuzde|kat)(?![a-z]))',
    (m, lang) {
      final n = m.namedGroup('n') == null ? 1 : numberOf(m.namedGroup('n')!);
      final c = _countOf(m.namedGroup('m'));
      if (n == null || c == null) return null;
      final r = _rateRecur(n, m.namedGroup('u')!, c);
      return r == null ? null : _recurTok(m, r.recur, penalty: r.penalty);
    },
  ),
  // "2 gün arayla", "iki günlük aralarla", "3 hafta arayla".
  Rule(
    r'\b(?<n>\d{1,2}|' +
        trNumAlt +
        r')\s*(?<u>gun|hafta|ay|yil)(?:luk|l[iu]k)?\s+ara(?:yla|larla|la)'
            r'(?![a-z])',
    (m, lang) {
      final r = _intervalRecur(m.namedGroup('n'), m.namedGroup('u')!);
      return r == null ? null : _recurTok(m, r);
    },
  ),
  // "2 günde 1 saat ders": aralık burada, "1 saat" süre kuralına kalır.
  Rule(
    r'\b(?:her\s+)?(?:(?<n>\d{1,2}|' +
        trNumAlt +
        r')\s*)?(?<u>gun|hafta|ay|yil|sene)(?:\s?(?:da|de|ta|te)|(?<=gun)e)'
            r'(?=\s*(?:1|bir|bi)\s+(?:saat(?!\s*\d{1,2}[:.]\d)|sa|dk|dakika|dak)(?![a-z]))',
    (m, lang) {
      final n = m.namedGroup('n') == null ? 1 : numberOf(m.namedGroup('n')!);
      if (n == null) return null;
      final r = _rateRecur(n, m.namedGroup('u')!, 1);
      return r == null ? null : _recurTok(m, r.recur, penalty: r.penalty);
    },
  ),
  // İngilizce oran: "twice a week", "3 times every 2 weeks", "3x a week",
  // "once every 2 days", "every second day", "every 3rd week".
  Rule(
    r'\b(?<m>once|twice|thrice|\d{1,2}\s*(?:x|times)|(?:' +
        enNumAlt +
        r')\s+times)\s+(?:a|per|every|each|in)\s+(?:(?<n>\d{1,2}|other|' +
        enNumAlt +
        r')\s+)?(?<u>days?|weeks?|months?|years?)(?![a-z])',
    (m, lang) {
      final nRaw = m.namedGroup('n');
      final n =
          nRaw == null
              ? 1
              : nRaw == 'other'
              ? 2
              : numberOf(nRaw);
      final c = _countOf(m.namedGroup('m')!.replaceAll(RegExp(r'\s+'), ' '));
      if (n == null || c == null) return null;
      final r = _rateRecur(n, m.namedGroup('u')!, c);
      return r == null ? null : _recurTok(m, r.recur, penalty: r.penalty);
    },
  ),
  Rule(r'\b(?:every|each)\s+(?<k>second|third|fourth|fifth|2nd|3rd|4th|5th)\s+'
      r'(?<u>day|week|month|year)(?![a-z])', (m, lang) {
    final r = _intervalRecur(
      '${_countOf(m.namedGroup('k'))}',
      m.namedGroup('u')!,
    );
    return r == null ? null : _recurTok(m, r);
  }),
  // Tekrar: "iki haftada bir", "3 günde bir", "her iki haftada bir".
  Rule(
    r'\b(?:her\s+)?(?<n>\d{1,2}|' +
        trNumAlt +
        r')\s+(?<u>gun|hafta|ay|yil|sene)(?:da|de|ta|te)\s+bir(?![a-z])',
    (m, lang) {
      final r = _intervalRecur(m.namedGroup('n'), m.namedGroup('u')!);
      return r == null ? null : _recurTok(m, r);
    },
  ),
  Rule(
    r'\bher\s+(?<n>\d{1,2}|' +
        trNumAlt +
        r')\s+(?<u>gun|hafta|ay|yil)(?![a-z])',
    (m, lang) {
      final r = _intervalRecur(m.namedGroup('n'), m.namedGroup('u')!);
      return r == null ? null : _recurTok(m, r);
    },
  ),
  Rule(
    r'\bgun\s+asiri(?![a-z])',
    (m, lang) => _recurTok(m, Recur('DAILY', interval: 2)),
  ),
  Rule(
    r'\b(?:every|each)\s+(?<n>other|\d{1,2}|' +
        enNumAlt +
        r')\s+(?<u>days?|weeks?|months?|years?)(?![a-z])',
    (m, lang) {
      final r = _intervalRecur(m.namedGroup('n'), m.namedGroup('u')!);
      return r == null ? null : _recurTok(m, r);
    },
  ),
  Rule(
    r'\b(?:bi-?weekly|fortnightly|every\s+fortnight)(?![a-z])',
    (m, lang) => _recurTok(m, Recur('WEEKLY', interval: 2)),
  ),
  // Tekrar: ayın belirli günü (günleri): "her ayın 15inde", "her ay 10da",
  // "her ayın birini", "her ayın 1 ve 15inde", "aylık 15inde".
  Rule(r'\b(?:her\s+ay(?:in)?|aylik)\s+(?<days>' + _domList + ')', (m, lang) {
    final days = _domValues(m.namedGroup('days')!);
    if (days == null) return null;
    return _recurTok(m, Recur('MONTHLY', byMonthDays: days));
  }),
  // Tekrar: ay başı / sonu / ortası: "her ayın başında", "her ay sonu",
  // "her aybaşı", "her ayın ortası".
  Rule(
    r'\bher\s+(?:ayin\s+|ay\s?)(?<k>basi|sonu|ortasi)(?:n(?:da|a))?'
    r'(?![a-z])',
    (m, lang) => _recurTok(
      m,
      Recur(
        'MONTHLY',
        byMonthDays: [
          switch (m.namedGroup('k')) {
            'basi' => 1,
            'sonu' => -1,
            _ => 15,
          },
        ],
      ),
    ),
  ),
  Rule(
    r'\bher\s+ayin\s+(?<fl>ilk|son)\s+gun(?:u|unde)?(?![a-z])',
    (m, lang) => _recurTok(
      m,
      Recur('MONTHLY', byMonthDays: [m.namedGroup('fl') == 'ilk' ? 1 : -1]),
    ),
  ),
  Rule(r'\b(?:(?:every|each)\s+month\s+on\s+the\s+|monthly\s+on\s+the\s+|'
      r'(?:every|each)\s+)(?<d>\d{1,2})(?:st|nd|rd|th)?(?:\s+of\s+the\s+month)?'
      r'(?![a-z\d])', (m, lang) {
    final d = int.parse(m.namedGroup('d')!);
    if (d < 1 || d > 31) return null;
    // "every 15" tek başına anlamsız: sıra eki ya da "month" şart.
    if (!m[0]!.contains('month') && !_ordinal.hasMatch(m[0]!)) {
      return null;
    }
    return _recurTok(m, Recur('MONTHLY', byMonthDays: [d]));
  }),
  Rule(
    r'\b(?:on\s+)?the\s+(?<d>\d{1,2})(?:st|nd|rd|th)?\s+of\s+(?:every|each)\s+'
    r'month(?![a-z])',
    (m, lang) {
      final d = int.parse(m.namedGroup('d')!);
      if (d < 1 || d > 31) return null;
      return _recurTok(m, Recur('MONTHLY', byMonthDays: [d]));
    },
  ),
  // Tekrar: "her salı ve perşembe", "every tuesday and thursday",
  // "her hafta pazartesi çarşamba cuma" (ayraçsız liste), "every week on
  // mon wed fri".
  Rule(
    r'\b(?:her\s+hafta|every\s+week(?:\s+on)?|her|every|each)\s+'
            r'(?<other>other\s+)?' +
        _wdAny +
        r'(?:(?:\s*(?:,|ve|and|ile|&)\s*|\s+)(?:her\s+|every\s+)?' +
        _wdAny +
        r')*(?:\s+gun(?:u|leri))?(?![a-z])',
    (m, lang) {
      final days = _weekdaysIn(m[0]!);
      if (days.isEmpty) return null;
      return _recurTok(
        m,
        Recur(
          'WEEKLY',
          byDay: days,
          interval: m.namedGroup('other') != null ? 2 : 1,
        ),
      );
    },
  ),
  // Tekrar: çoğul gün adı: "salıları", "salı ve perşembeleri", "tuesdays".
  Rule(
    r'\b(?:(?:' +
        wdTrAlt +
        r')(?:\s*(?:,|ve)\s*|\s+))*(?:' +
        wdTrAlt +
        r')(?:lari|leri)(?![a-z])',
    (m, lang) => _recurTok(m, Recur('WEEKLY', byDay: _weekdaysIn(m[0]!))),
  ),
  Rule(
    r'\b(?:on\s+)?(?:(?:' +
        wdEnAlt +
        r')s?\s*(?:,|and|&)\s*)*(?:' +
        wdEnAlt +
        r')s(?![a-z])',
    (m, lang) => _recurTok(m, Recur('WEEKLY', byDay: _weekdaysIn(m[0]!))),
  ),
  // Tekrar: "her" olmadan art arda iki ya da daha çok gün adı:
  // "pazartesi çarşamba cuma ders", "mon wed fri gym". Ders programı gibi
  // yazılır; tek seferlik okuma da mümkün olduğundan güven biraz düşer.
  Rule(
    r'\b' +
        _wdAny +
        r'(?:(?:\s*(?:,|ve|and|&)\s*|\s+)' +
        _wdAny +
        r')+(?![a-z])',
    (m, lang) {
      final days = _weekdaysIn(m[0]!).toSet();
      final rest = m.input.substring(m.end);
      // "cuma ve pazartesi arası": aralık, tekrar değil.
      if (_betweenAfter.hasMatch(rest)) return null;
      // İki gün tek seferlik de olabilir ("cuma cumartesi tatil"): ancak
      // ardından saat gelirse ders programı sayılır.
      if (days.length < 2 || days.length == 2 && !_timeAfter.hasMatch(rest)) {
        return null;
      }
      return _recurTok(m, Recur('WEEKLY', byDay: days.toList()))..penalty = 0.1;
    },
  ),
  // Tekrar: "her sabah", "every evening", "akşamları", "mornings".
  Rule(
    r'\b(?:(?:her|every|each)\s+(?<dp>' +
        dayPartAlt +
        r')|(?<dpl>ogleden\s+sonra|aksam|sabah|oglen|ogle|gece)(?:lari|leri)|'
            r'(?<dpe>morning|afternoon|evening|night)s)(?![a-z])',
    (m, lang) {
      final w =
          m.namedGroup('dp') ?? m.namedGroup('dpl') ?? m.namedGroup('dpe');
      return _recurTok(m, Recur('DAILY'), dp: dayPartOf(w!));
    },
  ),
  // Tekrar: günlük / haftalık / aylık / yıllık.
  Rule(
    r'\b(?:her\s+gunu?|hergun|every\s*day|each\s+day|daily|gunde\s+bir)'
    r'(?![a-z])',
    (m, lang) => _recurTok(m, Recur('DAILY')),
  ),
  Rule(
    r'\b(?:(?<w>her\s+hafta|haftada\s+bir|every\s+week|each\s+week|weekly|'
    r'once\s+a\s+week)|(?<mo>her\s+ay|ayda\s+bir|every\s+month|each\s+month|'
    r'monthly|once\s+a\s+month)|(?<y>her\s+yil|her\s+sene|yilda\s+bir|'
    r'senede\s+bir|every\s+year|each\s+year|yearly|annually|'
    r'once\s+a\s+year))(?![a-z])',
    (m, lang) => _recurTok(
      m,
      Recur(
        m.namedGroup('w') != null
            ? 'WEEKLY'
            : m.namedGroup('mo') != null
            ? 'MONTHLY'
            : 'YEARLY',
      ),
    ),
  ),

  // "ayın 15'i", "ayın 10da", "ayın 6sında", "ayın birinde". Saat
  // kurallarından önce: "10da" burada gün.
  Rule(r'\b(?:bu\s+)?ayin\s+(?<d>' + _dom + ')', (m, lang) {
    final d = _domValue(_domScan.firstMatch(m.namedGroup('d')!)![0]!);
    if (d == null) return null;
    return _tok(m, SpanKind.date)..date = DayOfMonthDate(d);
  }),
  // "ayın" olmadan iyelikli ay günü: "15 inde bilet al", "2'si kira",
  // "10unda toplantı", "20 sinde". İyelik eki şart (yalın "15te" saat
  // kalır); boşluklu yazımda "si/su" ya da "in/un + hal" gerekir ("15 i"
  // tek başına sayılmaz). "kitabın 15inde" gibi tamlamalar elenir.
  Rule(r"(?<![\d.,:/'])\b(?<d>\d{1,2})(?:[.']?s?[iu]|\s(?:s[iu]|[iu](?=n)))"
      r"(?:n(?:den|dan|de|da|e|a|i|u))?(?![a-z\d])"
      r"(?!\s*(?:tane|adet|kisi|sayfa|kez|kere|defa|dakika|dk|gun"
      r"|hafta|ay|yil|tl|lira|kg|km)(?![a-z]))", (m, lang) {
    final before = m.input.substring(0, m.start).trimRight();
    final prev = RegExp(r'([a-z]+)$').firstMatch(before)?[1];
    if (prev != null &&
        prev != 'her' &&
        RegExp(r'(?:[iu]n|nin|nun)$').hasMatch(prev)) {
      return null;
    }
    return _dayOfMonth(m);
  }),
  // "ocak 1de", "mart 15'inde" (ay adı önce).
  Rule(
    r'\b(?<mo>' +
        trMonthAlt +
        r")\s+(?<d>\d{1,2})(?![\d.:/]\d)" +
        _domSuf +
        r"(?:\s*,?\s*(?<y>\d{4}))?" +
        _end,
    (m, lang) => _dateTok(
      m,
      monthOf(m.namedGroup('mo')!),
      int.parse(m.namedGroup('d')!),
      _year(m.namedGroup('y')),
    ),
  ),

  // Süre: "yarım saat", "half an hour".
  Rule(r'\b(?:(?<in>in)\s+)?(?<w>yarim\s+saat|ceyrek\s+saat|half\s+an\s+hour|'
      r'half\s+hour|a\s+half\s+hour|quarter\s+of\s+an\s+hour|'
      r'an\s+hour\s+and\s+a\s+half|a\s+quarter\s+hour)(?:lik|luk|te|ta)?'
      r'(?<later>\s+sonra|\s+later|\s+from\s+now)?(?![a-z])', (m, lang) {
    final w = m.namedGroup('w')!;
    final minutes =
        w.contains('ceyrek') || w.contains('quarter')
            ? 15
            : w.contains('and a half')
            ? 90
            : 30;
    return _durationTok(m, minutes);
  }),
  // Süre: saat (+ dakika): "2 saat", "1,5 saat", "bir buçuk saat", "1h30m".
  Rule(
    r'(?<![\d.,:/])(?:\b(?<in>in)\s+)?(?:(?<n>\d{1,3}(?:[.,]\d{1,2})?)\s*|'
            r'\b(?<nw>' +
        numWordAlt +
        r')\s+)(?<buc>bucuk\s*)?(?:-\s*(?<n2>\d{1,3}(?:[.,]\d{1,2})?)\s*)?'
            r'(?:saat|sa|hours?|hrs?|h)(?:lik|luk|te|ta)?(?![a-z])'
            r'(?:\s*(?:ve\s+|and\s+)?(?<min>\d{1,2})\s*'
            r'(?:dakika|dak|dk|minutes?|mins?|min|m)(?:lik|luk)?(?![a-z]))?'
            r'(?<half>\s+and\s+a\s+half)?'
            r'(?<later>\s+sonra|\s+later|\s+from\s+now)?(?![a-z])',
    (m, lang) {
      final n =
          _decimal(m.namedGroup('n2')) ??
          _decimal(m.namedGroup('n')) ??
          numberOf(m.namedGroup('nw') ?? '')?.toDouble();
      if (n == null) return null;
      // "12.11 saat 14 randevu": gün.ay tarihi + "saat 14", süre değil.
      final raw = m.namedGroup('n');
      if (raw != null &&
          RegExp(r'^\d{1,2}\.\d{2}$').hasMatch(raw) &&
          RegExp(r'^\s+\d').hasMatch(m.input.substring(m.end))) {
        return null;
      }
      var hours = n;
      if (m.namedGroup('buc') != null || m.namedGroup('half') != null) {
        hours += 0.5;
      }
      final extra = int.tryParse(m.namedGroup('min') ?? '') ?? 0;
      return _durationTok(m, (hours * 60).round() + extra);
    },
  ),
  // Süre: dakika: "45 dk", "90 min", "on dakika", "45m".
  Rule(
    r'(?<![\d.,:/])(?:\b(?<in>in)\s+)?(?:(?<n>\d{1,3})\s*|\b(?<nw>' +
        numWordAlt +
        r')\s+)(?:dakika|dak|dk|minutes?|mins?|min|(?<=\d)m)'
            r'(?:lik|luk|da|de)?(?![a-z])'
            r'(?<later>\s+sonra|\s+later|\s+from\s+now)?(?![a-z])',
    (m, lang) {
      final n = numberOf(m.namedGroup('n') ?? m.namedGroup('nw')!);
      return n == null ? null : _durationTok(m, n);
    },
  ),

  // Göreli gün: "3 gün sonra", "in 3 days", "2 weeks later", "within 3 days".
  Rule(
    r'\b(?<n>\d{1,3}|' +
        trNumAlt +
        r')\s+(?<u>gun|hafta|ay|yil|sene)\s+sonra(?:ya|ki|si)?(?![a-z])',
    (m, lang) => _relativeTok(m),
  ),
  Rule(
    r'\b(?<w>in|within)\s+(?<n>\d{1,3}|' +
        enNumAlt +
        r')\s+(?<u>days?|weeks?|months?|years?)(?![a-z])',
    (m, lang) => _relativeTok(m)?..selfDeadline = m.namedGroup('w') == 'within',
  ),
  Rule(
    r'\b(?<n>\d{1,3}|' +
        enNumAlt +
        r')\s+(?<u>days?|weeks?|months?)\s+(?:later|from\s+now)(?![a-z])',
    (m, lang) => _relativeTok(m),
  ),

  // Mutlak tarih: ISO "2027-03-12".
  Rule(
    r"\b(?<y>\d{4})-(?<mo>\d{1,2})-(?<d>\d{1,2})(?!\d)" + _monSuf + _end,
    (m, lang) => _dateTok(
      m,
      int.parse(m.namedGroup('mo')!),
      int.parse(m.namedGroup('d')!),
      int.parse(m.namedGroup('y')!),
    ),
  ),
  // "12.03.2027", "12/03/27", "12-03-2027" (gün önce).
  Rule(
    r'(?<![\d.:/])(?<d>\d{1,2})(?<sep>[./-])(?<mo>\d{1,2})\k<sep>'
            r'(?<y>\d{4}|\d{2})(?!\d|[./]\d)' +
        _monSuf +
        _end,
    (m, lang) => _dateTok(
      m,
      int.parse(m.namedGroup('mo')!),
      int.parse(m.namedGroup('d')!),
      _year(m.namedGroup('y')),
    ),
  ),
  // "12 mart", "12 mart 2027", "12th of march", "1 ocak'ta".
  Rule(
    r'(?<![\d.:/])(?<d>\d{1,2})' +
        _ordSuf +
        r'\s*(?:of\s+)?(?<mo>' +
        monthAlt +
        r')\.?' +
        _monSuf +
        r"(?:\s*,?\s*(?<y>\d{4})(?:'?(?:de|da|te|ta))?)?" +
        _end,
    (m, lang) => _dateTok(
      m,
      monthOf(m.namedGroup('mo')!),
      int.parse(m.namedGroup('d')!),
      _year(m.namedGroup('y')),
    ),
  ),
  // "march 12", "mar 12th", "march 12, 2027".
  Rule(
    r'\b(?<mo>' +
        enMonthAlt +
        r')\.?\s+(?<d>\d{1,2})(?:st|nd|rd|th)?(?!\d|[.:/]\d)'
            r'(?:\s*,?\s*(?<y>\d{4}))?(?![a-z\d:])',
    (m, lang) => _dateTok(
      m,
      monthOf(m.namedGroup('mo')!),
      int.parse(m.namedGroup('d')!),
      _year(m.namedGroup('y')),
    ),
  ),

  // Saat aralığı: "14-16", "14:00–15:30 arası", "3-5pm", "saat 14-16".
  Rule(
    r'(?:\b(?:saat|from|between)\s+)?(?<![\d.:/,])' +
        _t('s') +
        r'\s*-\s*' +
        _t('e') +
        r'(?!\d|[.:/]\d)(?!\s*' +
        _units +
        r")(?:'?(?:ya|ye|a|e)\s+kadar|\s+arasi(?:nda)?)?" +
        _end,
    (m, lang) => _range(m, lang),
  ),
  Rule(
    r'\bfrom\s+' + _t('s') + r'\s+(?:to|till|until)\s+' + _t('e') + _end,
    (m, lang) => _range(m, lang),
  ),
  Rule(
    r'\bbetween\s+' + _t('s') + r'\s+and\s+' + _t('e') + _end,
    (m, lang) => _range(m, lang),
  ),
  Rule(
    r'(?:\bsaat\s+)?(?<![\d.:/,])' +
        _t('s') +
        r'\s+(?:ile|ila|ve)\s+' +
        _t('e') +
        r'\s+arasi(?:nda)?(?![a-z])',
    (m, lang) => _range(m, lang),
  ),
  Rule(
    r"(?:\bsaat\s+)?(?<![\d.:/,])" +
        _t('s') +
        r"'?(?:dan|den|tan|ten)\s+(?:saat\s+)?" +
        _t('e') +
        r"'?(?:ya|ye|a|e)(?:\s+kadar)?" +
        _end,
    (m, lang) => _range(m, lang),
  ),
  Rule(
    r'(?<![\d.:/,])' + _t('s') + r'\s+(?:to|till|until)\s+' + _t('e') + _end,
    (m, lang) => _range(m, lang, strong: true),
  ),

  // Gün dilimi + saat: "akşam 8'de", "sabah 9", "öğleden sonra 3", "gece 11".
  Rule(
    r"\b(?:(?<this>bu|this)\s+)?(?<dp>" +
        dayPartAlt +
        r")(?:'?(?:leyin|i))?\s+(?:(?:saat|at)\s+)?(?<![\d.:/])" +
        _t('') +
        r'(?!\d|[.:/]\d)' +
        _numSuf +
        _approx +
        _end,
    _dayPartTime,
  ),
  // "8 in the evening", "11 at night".
  Rule(r'(?:\bat\s+)?(?<![\d.:/])(?<h>\d{1,2})(?:[:.](?<m>\d{2}))?\s+'
      r'(?:in\s+the\s+(?<dp>morning|afternoon|evening)|at\s+(?<dp2>night|noon))'
      r'(?![a-z])', (m, lang) {
    final dp = dayPartOf(m.namedGroup('dp') ?? m.namedGroup('dp2')!);
    final h = int.parse(m.namedGroup('h')!);
    final mi = int.tryParse(m.namedGroup('m') ?? '') ?? 0;
    if (h > 23 || mi > 59) return null;
    return _tok(m, SpanKind.time)
      ..time = RawTime(h, minute: mi, literal: h == 0 || h >= 13, dayPart: dp)
      ..dayPart = dp;
  }),
  // "15:30", "at 9:30 pm", "15:30'da".
  Rule(
    r'(?:\b(?<pre>saat|at|around|about|approx)\s+|@\s*)?(?<![\d.:/])'
            r'(?<h>\d{1,2}):(?<m>\d{2})(?![\d:])(?:\s*(?<p>[ap])\.?m\b\.?)?' +
        _numSuf +
        _approx +
        _end,
    _clock,
  ),
  // "saat 3", "saat 9da", "at 9", "@9", "saat 15.30'da".
  Rule(
    r'(?:\b(?<pre>saat|at|around|about)\s+|@\s*)(?<h>\d{1,2})'
            r'(?:\.(?<m>\d{2}))?(?![\d:/]|[.,]\d)(?:\s*(?<p>[ap])\.?m\b\.?)?' +
        _numSuf +
        _approx +
        _end,
    _clock,
  ),
  // "3pm", "3 pm", "10.30am".
  Rule(
    r'(?:\b(?<pre>at|around|about)\s+)?(?<![\d.:/])(?<h>\d{1,2})'
    r'(?:[.:](?<m>\d{2}))?\s*(?<p>[ap])\.?m\b\.?(?![a-z\d])',
    _clock,
  ),
  // Nokta çifti: "15.30" saat, "12.03" tarih; belirsizse sonra çözülür.
  Rule(
    r"(?:\b(?<pre>saat|at)\s+)?(?<![\d.:/,])(?<a>\d{1,2})\.(?<b>\d{2})"
            r"(?!\d|\.\d)(?:\s*(?<p>[ap])\.?m\b\.?)?"
            r"(?:'?(?:dan|den|tan|ten|da|de|ta|te|ya|ye|a|e|si|i))?" +
        _end,
    (m, lang) {
      final a = int.parse(m.namedGroup('a')!);
      final b = int.parse(m.namedGroup('b')!);
      final mer = m.namedGroup('p');
      final forcedTime = m.namedGroup('pre') != null || mer != null;
      final timeOk = b <= 59 && (mer != null ? a >= 1 && a <= 12 : a <= 23);
      final dateOk = !forcedTime && a >= 1 && a <= 31 && b >= 1 && b <= 12;
      if (!timeOk && !dateOk) return null;
      if (timeOk && !dateOk) {
        final t = RawTime(
          a,
          minute: b,
          meridiem: mer,
          literal:
              mer == null &&
              (a == 0 || a >= 13 || m.namedGroup('a')!.startsWith('0')),
        );
        final tok = _tok(m, SpanKind.time)..time = t;
        if (m.namedGroup('pre') == 'at' && lang == Lang.tr) {
          tok.start = m.start + m[0]!.indexOf(_firstDigit);
        }
        return tok;
      }
      if (dateOk && !timeOk) return _dateTok(m, b, a, null);
      return _tok(m, SpanKind.time)
        ..ambiguousDot = true
        ..dotA = a
        ..dotB = b;
    },
  ),
  // "12/03".
  Rule(
    r'(?<![\d/.])(?<d>\d{1,2})/(?<mo>\d{1,2})(?![\d/])' + _monSuf + _end,
    (m, lang) => _dateTok(
      m,
      int.parse(m.namedGroup('mo')!),
      int.parse(m.namedGroup('d')!),
      null,
    ),
  ),
  // "15'te", "3'te", "9da"; "5'e kadar".
  Rule(r"(?<![\d.:/,])(?<h>\d{1,2})'?(?:da|de|ta|te)(?![a-z\d])" + _approx, (
    m,
    lang,
  ) {
    final hs = m.namedGroup('h')!;
    if (int.parse(hs) > 23) return null;
    return _tok(m, SpanKind.time)..time = _hourOnly(hs);
  }),
  Rule(r"(?<![\d.:/,])(?<h>\d{1,2})'?(?:ya|ye|a|e)(?=\s+kadar(?![a-z]))", (
    m,
    lang,
  ) {
    final hs = m.namedGroup('h')!;
    if (int.parse(hs) > 23) return null;
    return _tok(m, SpanKind.time)..time = _hourOnly(hs);
  }),

  // Gün adı: "cuma", "cumaya", "cuma günü", "bu cuma", "haftaya cuma",
  // "next friday", "friday next week".
  Rule(
    r'\b(?:(?<mod>gelecek\s+hafta(?:ki)?|onumuzdeki\s+hafta(?:ki)?|'
            r"next\s+week(?:'s)?|haftaya|gelecek|onumuzdeki|next|coming|bu|"
            r'this)\s+)?(?:(?<wd>' +
        wdFullAlt +
        r')' +
        _wdSuf +
        r'(?:\s+gun(?:u|une|unde|unden|e)?)?|(?<ab>' +
        wdAbbrAlt +
        '|' +
        wdTrShortAlt +
        r')\.?)(?:\s+(?<nw>next\s+week))?(?![a-z])',
    _weekday,
  ),
  // Hafta sonu, ay sonu.
  Rule(r'\b(?:(?<mod>bu|this|haftaya|gelecek|onumuzdeki|next)\s+)?'
      r"(?:hafta\s?sonu|weekend)(?:'?(?:nda|ndan|na|nu|ya|e|a))?(?![a-z])", (
    m,
    lang,
  ) {
    final mod = m.namedGroup('mod');
    final next = mod != null && mod != 'bu' && mod != 'this';
    return _tok(m, SpanKind.date)..date = WeekendDate(nextWeek: next);
  }),
  Rule(
    r'\b(?:bu\s+|this\s+)?(?:ay\s?sonu|end\s+of\s+(?:the\s+)?month|'
    r"month\s+end)(?:'?(?:nda|ndan|na|nu))?(?![a-z])",
    (m, lang) => _tok(m, SpanKind.date)..date = const MonthEndDate(),
  ),
  // Göreli günler: bugün, yarın, öbür gün, tomorrow...
  Rule(r'\b(?<w>yarindan\s+sonra|(?:the\s+)?day\s+after\s+tomorrow|obur\s+gun|'
      r'haftaya\s+bugun|a\s+week\s+from\s+today|bugun|today|tonight|yarin|'
      r"tomorrow|tmrw|tmr)(?:'?(?:ndan|nden|dan|den|nki|ki|ku|ne|ya|ye|e|a|u|"
      r'de|da))?(?![a-z])', (m, lang) {
    final w = m.namedGroup('w')!;
    final int days;
    if (w.startsWith('yarindan') ||
        w.contains('after') ||
        w.startsWith('obur')) {
      days = 2;
    } else if (w.contains('hafta') || w.contains('week')) {
      days = 7;
    } else if (w == 'bugun' || w == 'today' || w == 'tonight') {
      days = 0;
    } else {
      days = 1;
    }
    final tok = _tok(m, SpanKind.date)..date = RelativeDays(days);
    if (w == 'tonight') tok.dayPart = DayPart.evening;
    return tok;
  }),
  // "haftaya", "gelecek hafta", "next week", "next month".
  Rule(r'\b(?<w>gelecek\s+hafta|onumuzdeki\s+hafta|next\s+week|haftaya|'
      r"gelecek\s+ay|onumuzdeki\s+ay|next\s+month)(?:'?(?:ya|ye|a|e|ki|da|de|"
      r'ta|te|nin))?(?![a-z])', (m, lang) {
    final w = m.namedGroup('w')!;
    final month = w.endsWith('ay') || w.endsWith('month');
    return _tok(m, SpanKind.date)
      ..date =
          month
              ? const NextMonthDate()
              : const WeekdayDate(DateTime.monday, WeekdayMode.nextWeek);
  }),
  // Tek başına gün dilimi: "akşam", "yarın sabah", "bu akşam", "tonight".
  Rule(
    r'\b(?:(?<this>bu|this)\s+)?(?<dp>' +
        dayPartAlt +
        r")(?:'?(?:leyin|yin|ndan|dan|den|tan|ten|nda|si|ya|ye|i|a|e|da|de))?(?![a-z])",
    (m, lang) {
      final word = m.namedGroup('dp')!;
      final dp = dayPartOf(word);
      if (dp == null) return null;
      final tok = _tok(m, SpanKind.time)..dayPart = dp;
      if (m.namedGroup('this') != null || word == 'tonight') {
        tok.date = const RelativeDays(0);
      }
      return tok;
    },
  ),
  // "the 15th".
  Rule(
    r'\b(?:on\s+)?the\s+(?<d>\d{1,2})(?:st|nd|rd|th)(?![a-z])',
    (m, lang) => _dayOfMonth(m),
  ),

  // Öncelik.
  Rule(
    r'\b(?:(?<p3>cok\s+onemli|cok\s+acil|acilen|acil|very\s+important|urgent|'
    r'asap|high\s+priority|top\s+priority|yuksek\s+oncelik(?:li)?|'
    r'priority\s+high)|(?<p2>onemli|important|oncelikli|'
    r'orta\s+oncelik(?:li)?|medium\s+priority|priority\s+medium)|'
    r'(?<p1>dusuk\s+oncelik(?:li)?|low\s+priority|priority\s+low))(?![a-z])',
    (m, lang) => _tok(m, SpanKind.priority)
      ..priority =
          m.namedGroup('p3') != null
              ? 3
              : m.namedGroup('p2') != null
              ? 2
              : 1,
  ),
  Rule(r'!+', (m, lang) {
    final n = m.end - m.start;
    return _tok(m, SpanKind.priority)..priority = n > 3 ? 3 : n;
  }),
];

Tok? _relativeTok(RegExpMatch m) {
  final n = numberOf(m.namedGroup('n')!);
  if (n == null) return null;
  final u = m.namedGroup('u')!;
  final DateSpec spec;
  if (u.startsWith('gun') || u.startsWith('day')) {
    spec = RelativeDays(n);
  } else if (u.startsWith('hafta') || u.startsWith('week')) {
    spec = RelativeDays(7 * n);
  } else if (u.startsWith('ay') || u.startsWith('month')) {
    spec = RelativeMonths(n);
  } else {
    spec = RelativeMonths(12 * n);
  }
  return _tok(m, SpanKind.date)..date = spec;
}

Tok? _compactRange(RegExpMatch m) {
  final month = monthOf(m.namedGroup('mo')!);
  final d1 = int.parse(m.namedGroup('d1')!);
  final d2 = int.parse(m.namedGroup('d2')!);
  if (month == null || d1 < 1 || d2 > 31 || d2 <= d1) return null;
  if (d2 > DateTime(2028, month + 1, 0).day) return null;
  return _tok(m, SpanKind.date)
    ..date = AbsoluteDate(month, d1)
    ..rangeEnd = AbsoluteDate(month, d2);
}

Tok? _dayOfMonth(RegExpMatch m) {
  final d = int.parse(m.namedGroup('d')!);
  if (d < 1 || d > 31) return null;
  return _tok(m, SpanKind.date)..date = DayOfMonthDate(d);
}

/// Gün belirten parçadan hemen sonra gelen çıplak sayı: "yarın 15 toplantı".
final RegExp bareHourAfterDay = RegExp(
  r"\s+(?:saat\s+)?(?<h>\d{1,2})(?![\d.:/',])(?!\s*" + _units + r')(?![a-z])',
);
