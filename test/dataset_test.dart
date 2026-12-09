import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import 'parser_test_utils.dart';

/// Tablo tabanlı vakalar `data/tr.jsonl` ve `data/en.jsonl`'de: başka
/// dillerden ve araçlardan da kullanılabilsin diye Dart kodunun dışında.
/// Biçim: `data/README.md`.
void main() {
  for (final lang in ['tr', 'en']) {
    final rows = File('data/$lang.jsonl')
        .readAsLinesSync()
        .where((l) => l.trim().isNotEmpty)
        .map((l) => (jsonDecode(l) as Map).cast<String, Object?>());
    final groups = <String, List<Map<String, Object?>>>{};
    for (final r in rows) {
      groups.putIfAbsent(r['group']! as String, () => []).add(r);
    }
    group(lang, () {
      for (final MapEntry(key: name, value: cases) in groups.entries) {
        group(name, () => runCases([for (final c in cases) Case.fromJson(c)]));
      }
    });
  }
}
