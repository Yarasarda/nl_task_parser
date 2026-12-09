# Test dataset

382 hand-written sentences with the result `nl_task_parser` is expected to give: 264 Turkish
(`tr.jsonl`), 118 English (`en.jsonl`). They are everyday to-do and calendar phrasings: relative days,
weekdays, dates, times, ranges, durations, deadlines, recurrence and rates (`2 günde 1`,
`twice a week`), priority, subtasks, typos and spellings without Turkish letters.

The package's own tests read these files (`test/dataset_test.dart`), so every line passes on the
current version. The format is plain JSON Lines, so you can use it from any language: to test another
date or task parser, to compare against an LLM, or as a starting point for your own Turkish cases.

Also on Hugging Face as [`yarasa/nl-task-sentences`](https://huggingface.co/datasets/yarasa/nl-task-sentences)
(same rows, plus a `checked_fields` column because the viewer needs the same columns on every row).

## Format

One JSON object per line:

```json
{"input": "yarın 15'te diş hekimi", "now": "2026-10-23T10:00", "expect": {"title": "diş hekimi", "start": "2026-10-24T15:00"}, "group": "TR göreli günler"}
```

| Key | Meaning |
|---|---|
| `input` | The sentence as a user would type it |
| `now` | Reference time the sentence is read against (local time, no zone). Most cases use Friday 23 Oct 2026 10:00 |
| `expect` | The expected result. **Only the keys present are checked**; a key with `null` means the field must be empty |
| `group` | Topic the case belongs to |

Keys in `expect` (same meaning as in the [output model](../README.md#output-model)):

| Key | Type |
|---|---|
| `title` | string |
| `start`, `end`, `deadline`, `notBefore` | local date-time `YYYY-MM-DDTHH:MM`; all-day dates use `00:00` |
| `allDay` | boolean |
| `duration`, `estimate` | minutes (integer) |
| `recurrence` | RRULE-like string, e.g. `FREQ=WEEKLY;BYDAY=TU` |
| `priority` | 0 none, 1 low, 2 important, 3 urgent |
| `subtasks` | list of strings |

Every sentence produces exactly one task. Cases about multiple lines and span positions stay in the
Dart tests.

## Contributing

Found a sentence that is read wrongly? Open an issue with the sentence, the `now` and what you
expected, or send a pull request that adds a line here (and the fix, if you have one). `dart test`
runs the whole file.

## License

MIT, same as the package.
