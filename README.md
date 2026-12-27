# nl_task_parser

Rule-based natural-language task parser for **Turkish** and **English**, in pure Dart.

Type a plan the way you would say it, get a structured task back:

```text
"yarın 15'te diş hekimi 45 dk"  →  diş hekimi · Sat 24 Oct 15:00–15:45
"cumaya kadar rapor 3 saat !!"  →  rapor · deadline Fri 23:59 · estimate 3h · priority 2
"yrın 9da kahvaltı"             →  kahvaltı · Sat 24 Oct 09:00 · "yrın" corrected to "yarın"

"tomorrow 3pm call with Ali"    →  call with Ali · Sat 24 Oct 15:00
"every friday 7pm gym"          →  gym · FREQ=WEEKLY;BYDAY=FR · 19:00
"finish thesis by monday"       →  finish thesis · deadline Mon 23:59
"ayın 1i ile 15i arasında fatura öde"  →  fatura öde · not before the 1st · deadline the 15th 23:59
"15-20 aralık tatil"                   →  tatil · all day 15–20 Dec
```

No network, no model, no dependencies. It is fast enough to run on every keystroke, and it tells you
*which characters* it recognised, so a text field can highlight them live.

It is the parser behind **Jotslot** (Turkish: **Yazıver**), a planner for Android that runs entirely on the
phone: [see it in a real app on Google Play](https://play.google.com/store/apps/details?id=com.yarasa.yaziver).

## Features

- **Dates:** relative (`yarın`, `öbür gün`, `tomorrow`, `in 3 days`), weekdays (`pazartesi`, `Sal`, `friday`),
  absolute (`15 ekim`, `15.10`, `Oct 15`).
- **Times and ranges:** `15'te`, `saat 9`, `19:00`, `3pm`, `14-16`.
- **Durations and estimates:** `45 dk`, `2 saat`, `1.5h`. Without a fixed time, a duration becomes an estimate.
- **Deadlines:** `cumaya kadar`, `by monday`, `bu hafta içinde`.
- **Date ranges:** `ayın 1-15 arası`, `pazartesiden cumaya kadar`, `15-20 aralık`, `between nov 15 and nov 20`.
  A work window gives a deadline plus `notBefore`; a bare range or an event word (`tatil`, `trip`) gives an
  all-day band.
- **Recurrence** as an RRULE string: `her salı` → `FREQ=WEEKLY;BYDAY=TU`, `her ayın 1 ve 15inde` →
  `FREQ=MONTHLY;BYMONTHDAY=1,15`. Everyday Turkish spellings of month days work: `10da`, `6sında`,
  `15ini`, `27 sinde`, `birini`, `on beşinde`, `her ay sonu`.
- **Priority** (`!`, `!!`, `acil`, `urgent`) and **subtasks** (`toplantı: sunum, bütçe`).
- **Typo tolerance:** `yrın`, `perşmbe`, `tomorow`, `fridy` are corrected, and the span is marked `corrected`.
- **Spans + confidence:** every recognised piece comes with its `[start, end)` range in the original input.
  Each task carries a 0–1 confidence, so you can fall back to something heavier (e.g. an on-device LLM)
  only when it is low.
- **Mixed language:** the language is guessed per line, and most rules work in both languages.

## Usage

```dart
import 'package:nl_task_parser/nl_task_parser.dart';

void main() {
  const parser = RuleExtractor();
  final now = DateTime(2026, 10, 23, 10); // optional, defaults to DateTime.now()

  // Turkish
  final tr = parser.parse("yarın 15'te diş hekimi 45 dk", now: now).tasks.single;
  print(tr.title);      // diş hekimi
  print(tr.start);      // 2026-10-24 15:00:00.000
  print(tr.end);        // 2026-10-24 15:45:00.000
  print(tr.spans);      // [ParsedSpan(0, 5, date), ParsedSpan(6, 11, time), ParsedSpan(23, 28, duration)]
  print(tr.confidence); // 0.95

  // English
  final en = parser.parse('every friday 7pm gym', now: now).tasks.single;
  print(en.title);      // gym
  print(en.start);      // 2026-10-23 19:00:00.000
  print(en.recurrence); // FREQ=WEEKLY;BYDAY=FR
  print(en.spans);      // [ParsedSpan(0, 12, recurrence), ParsedSpan(13, 16, time)]
}
```

Every non-empty line becomes one task, so you can paste several lines at once.
`parse` is synchronous, for live previews. `extract` is the same call behind the async `TaskExtractor`
interface, so you can swap in another implementation.

More inputs and their output: [`example/example.dart`](example/example.dart).

## Try it on your own sentences

Clone the repo and run the playground. It shows what was recognised (in brackets) and every field:

```console
$ dart run example/try_it.dart "12.11 saat 14 randevu" --now 2026-10-23T10:00
"12.11 saat 14 randevu"
  marked      [12.11]date [saat 14]time randevu
  title       randevu
  start       2026-11-12 Thu 14:00
  confidence  0.90
```

Run a whole list, one sentence per line (`#` lines are comments):

```console
$ dart run example/try_it.dart -f example/sentences/tr.txt --now 2026-10-23T10:00
6 günde 2 koşu        → title="koşu"  start=2026-10-23 Fri 00:00  allDay  FREQ=DAILY;INTERVAL=3  c=0.95
haftada 3 spor        → title="spor"  start=2026-10-23 Fri 00:00  allDay  FREQ=WEEKLY;BYDAY=MO,WE,FR  c=0.90
```

With no sentence it asks interactively. Ready-made lists with everyday spellings, typos and tricky
cases: [`example/sentences/tr.txt`](example/sentences/tr.txt) and
[`example/sentences/en.txt`](example/sentences/en.txt).

**Found a sentence it gets wrong?** Open an issue with the sentence, the `--now` you used and what you
expected. A failing line from these lists is the fastest way to a fix.

## Test dataset

The 410 table cases the tests use are plain JSON Lines in [`data/`](data/): 288 Turkish and 122
English sentences, each with a reference time and the expected title, dates, duration, recurrence and
so on. Use them from any language to test another parser or an LLM. Format and contribution notes:
[`data/README.md`](data/README.md). Also on Hugging Face:
[`yarasa/nl-task-sentences`](https://huggingface.co/datasets/yarasa/nl-task-sentences).

## Output model

| Field | Meaning |
|---|---|
| `title` | What is left after the recognised parts are removed |
| `start`, `end` | Start and end; `end` comes from a range (`14-16`) or start + duration |
| `allDay` | Date without a time |
| `duration` | Only when there is a fixed start time |
| `estimate` | Workload without a fixed time (`3 saat cumaya kadar`) |
| `deadline` | `cumaya kadar` / `by friday`; 23:59 if no time is given |
| `notBefore` | First day of a work window (`ayın 1-15 arası` → the 1st); null when it is today or earlier |
| `recurrence` | RRULE-like string, e.g. `FREQ=WEEKLY;BYDAY=TU` |
| `priority` | 0 none, 1 low, 2 important, 3 urgent |
| `subtasks` | Items after a colon |
| `spans` | Recognised pieces (`SpanKind`: date, time, duration, recurrence, priority, deadline) |
| `confidence` | 0–1. The result-level confidence is the lowest of its tasks |

`foldForMatch` is exported too. It lowercases a string and folds Turkish letters to ASCII
(`ç→c, ğ→g, ı/İ→i, ö→o, ş→s, ü→u`) without changing its length, so positions in the folded text match the original.

## Türkçe

Düz cümleyle yazılan planı (`yarın 15'te diş hekimi 45 dk`) yapılandırılmış göreve çeviren kural tabanlı
ayrıştırıcı. Tarih, saat, aralık, süre, son tarih, tekrar (RRULE), öncelik ve alt görevleri tanır. Yazım
hatalarını düzeltir. Her parçanın girdideki konumunu ve bir güven skoru döner. Ağ ve model kullanmaz,
bağımlılığı yoktur.

Testlerdeki 410 vaka (288 Türkçe, 122 İngilizce cümle ve beklenen sonuç) [`data/`](data/) altında
JSON Lines olarak duruyor; başka ayrıştırıcıları ya da dil modellerini sınamak için kullanılabilir.

Tamamen yerel çalışan planlayıcı uygulamam [Yazıver](https://play.google.com/store/apps/details?id=com.yarasa.yaziver)'in
ayrıştırıcısından ayrılmıştır. Kaynak koddaki belge yorumları Türkçedir.

## License

MIT © 2026 Arda Kaan Özsoy
