import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:saferide_campus/features/attendance/data/attendance_repository.dart';
import 'package:saferide_campus/features/attendance/models/boarding_record.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  BoardingRecord recordFor({
    String studentId = 'F24-BSSE-0068',
    String studentName = 'Ali Raza',
    String routeId = 'route-a',
    DateTime? boardedAt,
    String method = 'manual',
  }) {
    return BoardingRecord(
      id: 'BRD-483920',
      studentId: studentId,
      studentName: studentName,
      routeId: routeId,
      boardedAt: boardedAt ?? DateTime(2026, 12, 5, 7, 42),
      method: method,
    );
  }

  test('starts empty', () async {
    final attendance = AttendanceRepository();
    await attendance.load();
    expect(attendance.records, isEmpty);
    expect(attendance.boardedCount('route-a', DateTime(2026, 12, 5)), 0);
    expect(attendance.boardedTodayCount(), 0);
  });

  test('marked boardings persist and load back', () async {
    final attendance = AttendanceRepository();
    await attendance.load();
    await attendance.markBoarded(recordFor());
    await attendance.markBoarded(
      recordFor(studentId: 'F24-BSSE-0071', studentName: 'Sara Ahmed'),
    );

    final reloaded = AttendanceRepository();
    await reloaded.load();
    expect(reloaded.boardedCount('route-a', DateTime(2026, 12, 5)), 2);
    expect(
      reloaded.boardedStudentIds('route-a', DateTime(2026, 12, 5)),
      <String>{'F24-BSSE-0068', 'F24-BSSE-0071'},
    );
    expect(reloaded.records.first.method, 'manual');
  });

  test('marking the same student twice on the same day is idempotent',
      () async {
    final attendance = AttendanceRepository();
    await attendance.load();
    final first = await attendance.markBoarded(recordFor());
    final second = await attendance.markBoarded(
      recordFor().copyWith(id: 'BRD-999999', method: 'scan'),
    );

    expect(second.id, first.id);
    expect(second.method, 'manual');
    expect(attendance.boardedCount('route-a', DateTime(2026, 12, 5)), 1);
    expect(attendance.records.length, 1);
  });

  test('unmark removes the record so a mistaken tap can be undone', () async {
    final attendance = AttendanceRepository();
    await attendance.load();
    await attendance.markBoarded(recordFor());
    await attendance.markBoarded(
      recordFor(studentId: 'F24-BSSE-0071', studentName: 'Sara Ahmed'),
    );

    await attendance.unmarkBoarded(
      'F24-BSSE-0068',
      'route-a',
      DateTime(2026, 12, 5),
    );
    expect(attendance.boardedCount('route-a', DateTime(2026, 12, 5)), 1);
    expect(
      attendance.boardedStudentIds('route-a', DateTime(2026, 12, 5)),
      <String>{'F24-BSSE-0071'},
    );

    // Unmarking a student who never boarded is a no-op, not a crash.
    await attendance.unmarkBoarded(
      'F24-BSSE-9999',
      'route-a',
      DateTime(2026, 12, 5),
    );
    expect(attendance.boardedCount('route-a', DateTime(2026, 12, 5)), 1);
  });

  test('attendance is isolated per route and per date', () async {
    final attendance = AttendanceRepository();
    await attendance.load();
    await attendance.markBoarded(recordFor());
    await attendance.markBoarded(
      recordFor().copyWith(
        id: 'BRD-483921',
        routeId: 'route-b',
      ),
    );
    await attendance.markBoarded(
      recordFor().copyWith(
        id: 'BRD-483922',
        boardedAt: DateTime(2026, 12, 6, 7, 42),
      ),
    );

    expect(attendance.boardedCount('route-a', DateTime(2026, 12, 5)), 1);
    expect(attendance.boardedCount('route-b', DateTime(2026, 12, 5)), 1);
    expect(attendance.boardedCount('route-a', DateTime(2026, 12, 6)), 1);
    expect(attendance.boardedCount('route-a', DateTime(2026, 12, 7)), 0);
    expect(attendance.records.length, 3);
  });

  test('corrupt stored JSON loads as empty, and a bad entry is skipped',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      AttendanceRepository.recordsKey: jsonEncode(<Object>[
        recordFor().toJson(),
        'not-a-record',
        <String, Object>{'studentId': 'missing-fields'},
      ]),
    });
    final attendance = AttendanceRepository();
    await attendance.load();
    expect(attendance.records.length, 1);
    expect(attendance.records.first.studentName, 'Ali Raza');

    SharedPreferences.setMockInitialValues(<String, Object>{
      AttendanceRepository.recordsKey: 'not-json',
    });
    final broken = AttendanceRepository();
    await broken.load();
    expect(broken.records, isEmpty);
  });

  test('nextId looks like BRD- plus six digits', () {
    final attendance = AttendanceRepository();
    expect(attendance.nextId(), matches(RegExp(r'^BRD-\d{6}$')));
  });
}
