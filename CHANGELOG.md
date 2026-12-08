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
