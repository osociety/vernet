import 'dart:convert';

import 'package:injectable/injectable.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vernet/models/network_finding.dart';

/// Remembers which finding recommendations the user marked done.
///
/// A mark is keyed by device address, finding code and port, so it survives
/// closing the app but not a scan that still reports the issue: the page only
/// counts a mark made after that scan started.
@injectable
class FindingRemediationRepository {
  static const _marksKey = 'findingRemediation.done';

  Future<Map<String, DateTime>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = prefs.getString(_marksKey);
    if (encoded == null) return {};
    try {
      final decoded = jsonDecode(encoded) as Map<String, dynamic>;
      final marks = <String, DateTime>{};
      for (final entry in decoded.entries) {
        final value = entry.value;
        if (value is! String) continue;
        final at = DateTime.tryParse(value);
        if (at != null) marks[entry.key] = at;
      }
      return marks;
    } on Object {
      return {};
    }
  }

  Future<void> markDone(String findingKey, {DateTime? at}) async {
    final marks = await load();
    marks[findingKey] = at ?? DateTime.now();
    await _save(marks);
  }

  Future<void> markOpen(String findingKey) async {
    final marks = await load();
    marks.remove(findingKey);
    await _save(marks);
  }

  Future<void> _save(Map<String, DateTime> marks) async {
    final prefs = await SharedPreferences.getInstance();
    if (marks.isEmpty) {
      await prefs.remove(_marksKey);
      return;
    }
    await prefs.setString(
      _marksKey,
      jsonEncode({
        for (final entry in marks.entries)
          entry.key: entry.value.toIso8601String(),
      }),
    );
  }

  static String keyFor(NetworkFinding finding) =>
      '${finding.deviceAddress ?? ''}|${finding.code.name}|${finding.port}';

  /// Whether [markedAt] still describes the current report: a scan that ran
  /// after the mark saw the issue again, so the recommendation is open.
  static bool isDone(DateTime? markedAt, DateTime? scanStartTime) =>
      markedAt != null &&
      (scanStartTime == null || markedAt.isAfter(scanStartTime));
}
