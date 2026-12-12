import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/boarding_record.dart';

/// Persists the driver's boarding attendance on this device, so the
/// "who boarded today" list survives restarts with no account or backend.
///
/// One student can only be boarded once per route per day — marking the
/// same student again on the same date returns the existing record, never
/// a duplicate. A corrupt stored entry is skipped, never a crash. There is
/// no multi-device sync: a second phone keeps its own attendance, and
/// sharing attendance across phones is roadmap.
class AttendanceRepository extends ChangeNotifier {
  AttendanceRepository();

  static const String recordsKey = 'saferide_attendance_v1';

  List<BoardingRecord> _records = <BoardingRecord>[];

  List<BoardingRecord> get records => List.unmodifiable(_records);

  /// All boardings on [routeId] for the day of [date].
  List<BoardingRecord> recordsForDate(String routeId, DateTime date) {
    final key = BoardingRecord.dateKey(date);
    return _records
        .where((record) => record.routeId == routeId && record.dayKey == key)
        .toList();
  }

  /// All boardings on any route for the day of [date].
  List<BoardingRecord> recordsForDay(DateTime date) {
    final key = BoardingRecord.dateKey(date);
    return _records.where((record) => record.dayKey == key).toList();
  }

  /// Ids of the students boarded on [routeId] on the day of [date].
  Set<String> boardedStudentIds(String routeId, DateTime date) {
    return recordsForDate(routeId, date)
        .map((record) => record.studentId)
        .toSet();
  }

  /// The boarding record for [studentId] on [routeId] on the day of
  /// [date], or null when the student has not boarded yet that day.
  BoardingRecord? recordFor(String studentId, String routeId, DateTime date) {
    final key = BoardingRecord.dateKey(date);
    for (final record in _records) {
      if (record.studentId == studentId &&
          record.routeId == routeId &&
          record.dayKey == key) {
        return record;
      }
    }
    return null;
  }

  /// How many students boarded on [routeId] on the day of [date].
  int boardedCount(String routeId, DateTime date) {
    return recordsForDate(routeId, date).length;
  }

  /// How many students boarded on any route today.
  int boardedTodayCount() {
    return recordsForDay(DateTime.now()).length;
  }

  /// Loads the stored records. Call once at startup.
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _records = _decodeList(prefs.getString(recordsKey));
    notifyListeners();
  }

  /// A corrupt stored entry loads as an empty list, never a crash; a
  /// single bad record is dropped rather than wiping the whole list.
  List<BoardingRecord> _decodeList(String? raw) {
    if (raw == null) return <BoardingRecord>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <BoardingRecord>[];
      final items = <BoardingRecord>[];
      for (final entry in decoded) {
        try {
          if (entry is Map<String, dynamic>) {
            items.add(BoardingRecord.fromJson(entry));
          }
        } catch (_) {
          // One bad record must not wipe the rest of the list.
        }
      }
      return items;
    } catch (_) {
      return <BoardingRecord>[];
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      recordsKey,
      jsonEncode(_records.map((record) => record.toJson()).toList()),
    );
  }

  /// Next id for a new record, e.g. "BRD-483920": the prefix plus six
  /// digits from the current time, so ids are unique in practice.
  String nextId() {
    final millis = DateTime.now().millisecondsSinceEpoch % 1000000;
    return 'BRD-${millis.toString().padLeft(6, '0')}';
  }

  /// Marks [record]'s student boarded. Idempotent per student per route
  /// per date: marking the same student again on the same day returns the
  /// existing record and stores nothing new.
  Future<BoardingRecord> markBoarded(BoardingRecord record) async {
    final existing = recordFor(
      record.studentId,
      record.routeId,
      record.boardedAt,
    );
    if (existing != null) return existing;
    _records = <BoardingRecord>[..._records, record];
    await _persist();
    notifyListeners();
    return record;
  }

  /// Removes the boarding record for [studentId] on [routeId] on the day
  /// of [date], so a driver can undo a mistaken tap. A no-op when the
  /// student was not boarded that day.
  Future<void> unmarkBoarded(
    String studentId,
    String routeId,
    DateTime date,
  ) async {
    final key = BoardingRecord.dateKey(date);
    final before = _records.length;
    _records = _records
        .where(
          (record) => !(record.studentId == studentId &&
              record.routeId == routeId &&
              record.dayKey == key),
        )
        .toList();
    if (_records.length == before) return;
    await _persist();
    notifyListeners();
  }
}
