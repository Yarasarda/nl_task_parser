## 0.3.2

- **Day of month without `ayın`.** `15 inde bilet al`, `15'inde`, `2 si kira öde`, `2'si`,
  `10unda`, `3 ünde`, `15ine kadar` are read as that day of the month (next occurrence).
  A possessive suffix is required, so `15te` stays a time; genitive phrases like
  `kitabın 15inde` and counts (`2si 3 tane`) are left alone.

## 0.3.1

- **Weekday lists without separators.** `her hafta pazartesi çarşamba cuma`, `her pazartesi
  çarşamba cuma`, `pazartesi çarşamba cumaları`, `every monday wednesday friday` and
  `every week on mon wed fri` repeat on every listed day (was: only the first one).
- `her hafta` followed by days (`her hafta pazartesi ve perşembe 18:00`) is read as those days,
  not as "weekly" plus a single date.
- Three or more day names in a row without `her` (`pazartesi çarşamba cuma ders`, `mon wed fri gym`)
  repeat weekly; two days do so only with a time (`salı perşembe 18:00 spor`), so
  `cuma cumartesi tatil` and `cuma ve pazartesi arası` stay one-off. Slightly lower confidence.
- Short Turkish day names `çrş`, `prş` and `pzr`.
- **Test dataset.** The table cases moved out of the Dart tests into `data/tr.jsonl` and
  `data/en.jsonl` (JSON Lines: sentence, reference time, expected fields), usable from any language;
  see `data/README.md`. Also on Hugging Face as `yarasa/nl-task-sentences`.

## 0.3.0

- **Rates.** `2 günde 1`, `6 günde 2` (every 3 days), `5 günde 2` (rounded to every 3 days, lower
  confidence), `haftada 3` / `haftada 3 gün` (Mon/Wed/Fri), `ayda 2` (1st and 15th), `yılda 4`
  (every 3 months), `günde 1`, `her 3 haftada 1 defa`, with `kez/kere/defa/sefer`, colloquial `bi`,
  dative `2 güne 1`, joined or split spellings (`2günde1`, `2 gün de 1`) and `2 gün arayla`.
  English: `twice a week`, `3 times a week`, `3x a week`, `2 times every 6 days`,
  `every second day`, `every 3rd week`.
- A following duration stays a duration (`2 günde 1 saat ders` = every 2 days, 1 h estimate);
  measures are not rates (`3 ayda 2 kilo ver`).
- **Playground.** `dart run example/try_it.dart` tries your own sentences (one, a file or
  interactively) and shows the recognised parts; sample lists in `example/sentences/` (TR, EN).
- Fixed: `12.11 saat 14 randevu` was read as a 12 h 7 min duration (now 12 Nov 14:00).
- Fixed: `every 2nd day` was read as the 2nd of every month; `haftada 3 spor` and `3 haftada 1`
  were read as a time next week.

## 0.2.1

- Recurring work window (`her ayın 1-15 arası fatura`): when today is inside the window, the
  series starts with the current period (`start` = this month's 1st), so this month counts too.

## 0.2.0

- **Date ranges.** `ayın 1'i ile 15'i arasında`, `ayın 1-15 arası`, `pazartesiden cumaya kadar`,
  `15 aralıktan 20 aralığa kadar`, `15-20 aralık`, `nov 15-20`, `between nov 15 and nov 20`,
  `from nov 2 to nov 6`, `her ayın 1-15 arası`, `bu hafta içinde`, `ay boyunca`, `ocak boyunca`.
  A work window ("arasında", "kadar", "between") becomes a `deadline` at the end of the range plus
  the new `notBefore` field; a bare range (`15-20 aralık`) or an event word (`tatil`, `staj`,
  `trip`, `vacation`...) becomes an all-day `start`–`end` band. If today is inside the range, the
  window starts today.
- New `ExtractedTask.notBefore`: first day of a work window (null when it is today or earlier).
- `hafta içinde` now means "by the end of this week", not a weekday recurrence (`hafta içi` still is).
- **Day of month, everyday Turkish spellings:** `her ayın 10da` (a day, not 10:00), `ocak 1de`,
  back-vowel suffixes (`6sında`, `9unda`, `10'una`), accusative (`15ini`), spaced or dotted
  suffixes (`27 sinde`, `1.inde`), number words (`birini`, `on beşinde`, `yirmi beşinde`),
  `her ay başı / sonu / ortası`, `her aybaşı`, several days (`her ayın 1 ve 15inde` →
  `BYMONTHDAY=1,15`), `aylık 15inde`.

## 0.1.2

- README: more English examples, English usage snippet.

## 0.1.1

- Shorter package description (pub.dev recommends 60-180 characters).

## 0.1.0

- Initial release, extracted from the Plan app's parser.
- Turkish and English: dates, weekdays, times, ranges, durations, estimates, deadlines,
  recurrence (RRULE), priority, subtasks.
- Typo tolerance (`yrın`, `perşmbe`, `tomorow`) with `corrected` spans.
- Recognised spans with character positions and a per-task confidence score.
