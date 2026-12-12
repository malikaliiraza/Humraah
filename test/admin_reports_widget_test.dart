import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saferide_campus/features/admin/data/admin_repository.dart';
import 'package:saferide_campus/features/admin/models/admin_student.dart';
import 'package:saferide_campus/features/admin/presentation/admin_reports_screen.dart';
import 'package:saferide_campus/features/attendance/data/attendance_repository.dart';
import 'package:saferide_campus/features/attendance/models/boarding_record.dart';
import 'package:saferide_campus/features/routes/data/repositories/route_repository.dart';
import 'package:saferide_campus/features/trips/data/models/recorded_trip.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const studentA = AdminStudent(
    id: 'STU-483920',
    name: 'Ali Raza',
    studentId: 'F24-BSSE-0068',
    routeId: 'route-a',
    routeName: 'Route A',
  );
  const studentB = AdminStudent(
    id: 'STU-483921',
    name: 'Sara Ahmed',
    studentId: 'F24-BSSE-0071',
    routeId: 'route-a',
    routeName: 'Route A',
  );

  BoardingRecord boarding({
    required String studentId,
    required DateTime boardedAt,
    String method = 'manual',
  }) {
    return BoardingRecord(
      id: 'BRD-$studentId',
      studentId: studentId,
      studentName: 'Student $studentId',
      routeId: 'route-a',
      boardedAt: boardedAt,
      method: method,
    );
  }

  RecordedTrip trip(int delay, {String? dateIso}) {
    final today = DateTime.now();
    return RecordedTrip(
      routeId: 'route-a',
      dateIso: dateIso ??
          '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}',
      scheduledDepartureMinutes: 450,
      actualDelayMinutes: delay,
    );
  }

  Future<void> pumpReports(
    WidgetTester tester, {
    List<AdminStudent> students = const <AdminStudent>[],
    List<BoardingRecord> records = const <BoardingRecord>[],
    List<RecordedTrip> trips = const <RecordedTrip>[],
  }) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      AdminRepository.studentsKey:
          jsonEncode(students.map((s) => s.toJson()).toList()),
      AttendanceRepository.recordsKey:
          jsonEncode(records.map((r) => r.toJson()).toList()),
      'saferide_trip_history_v1':
          trips.map((t) => jsonEncode(t.toJson())).toList(),
    });
    final admin = AdminRepository();
    await admin.load();
    final attendance = AttendanceRepository();
    await attendance.load();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<RouteRepository>.value(
            value: RouteRepository(),
          ),
          ChangeNotifierProvider<AdminRepository>.value(value: admin),
          ChangeNotifierProvider<AttendanceRepository>.value(
            value: attendance,
          ),
        ],
        child: const MaterialApp(home: AdminReportsScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('seeded reports show summary cards and route rows',
      (tester) async {
    final today = DateTime.now();
    // Boardings are stamped relative to now, not at a fixed hour: the
    // test VM runs in UTC while the user is in PKT, so a fixed 7:40 AM
    // boarding can still be "in the future" here and the report
    // correctly excludes future boardings.
    final oneHourAgo = today.subtract(const Duration(hours: 1));
    final fiftyMinutesAgo = today.subtract(const Duration(minutes: 50));
    await pumpReports(
      tester,
      students: const <AdminStudent>[studentA, studentB],
      records: <BoardingRecord>[
        boarding(
          studentId: 'F24-BSSE-0068',
          boardedAt: oneHourAgo,
          method: 'scan',
        ),
        boarding(
          studentId: 'F24-BSSE-0071',
          boardedAt: fiftyMinutesAgo,
        ),
      ],
      trips: <RecordedTrip>[trip(0), trip(5)],
    );

    expect(find.text('Reports'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Last 7 days'), findsOneWidget);
    expect(find.text('All time'), findsOneWidget);

    // Summary cards: 2 boardings, 2 students, half the trips on time,
    // average delay 2.5 minutes.
    expect(find.text('Boardings'), findsOneWidget);
    expect(find.text('Students boarded'), findsOneWidget);
    expect(find.text('On-time'), findsOneWidget);
    expect(find.text('50.0%'), findsOneWidget);
    expect(find.text('2.5 min'), findsOneWidget);

    // Attendance row for Route A: both students boarded.
    expect(find.text('2 / 2 students (100.0%)'), findsOneWidget);
    expect(find.text('Boardings: 2'), findsOneWidget);
    expect(find.text('QR scans: 1 · Manual: 1'), findsOneWidget);

    // Delay row for Route A: two trips, one on time, worst 5 minutes.
    // The delays section sits below the fold, so scroll it into view
    // first — ListView only builds what is on screen.
    await tester.scrollUntilVisible(
      find.text('Trips: 2 • On time: 1'),
      500.0,
    );
    await tester.pumpAndSettle();
    expect(find.text('Trips: 2 • On time: 1'), findsOneWidget);
    expect(
      find.text('Avg delay: 2.5 min • Worst delay: 5 min'),
      findsOneWidget,
    );

    // Routes B and C have no students enrolled. An exact count is not
    // asserted: ListView only builds cards near the viewport, so a card
    // scrolled out of the cache extent is not in the tree.
    expect(
      find.text('No students enrolled on this route yet'),
      findsWidgets,
    );

    // The share action is present (never tapped in tests).
    expect(find.byTooltip('Share report as CSV'), findsOneWidget);
  });

  testWidgets('empty reports show honest empty states', (tester) async {
    await pumpReports(tester);

    expect(find.text('Reports'), findsOneWidget);
    expect(
      find.text(
        'No boarding records yet — mark attendance in driver mode and it appears here.',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'No trips recorded yet — complete a trip from live tracking and it appears here.',
      ),
      findsOneWidget,
    );
    // No trips means the on-time and average-delay cards read "—".
    expect(find.text('—'), findsNWidgets(2));
  });

  testWidgets('switching period recomputes the report', (tester) async {
    final threeDaysAgo = DateTime.now().subtract(const Duration(days: 3));
    await pumpReports(
      tester,
      students: const <AdminStudent>[studentA],
      records: <BoardingRecord>[
        boarding(
          studentId: 'F24-BSSE-0068',
          boardedAt: DateTime(
            threeDaysAgo.year,
            threeDaysAgo.month,
            threeDaysAgo.day,
            7,
            40,
          ),
        ),
      ],
    );

    // Today has no boardings.
    expect(
      find.text(
        'No boarding records yet — mark attendance in driver mode and it appears here.',
      ),
      findsOneWidget,
    );

    // Last 7 days includes the boarding from three days ago.
    await tester.tap(find.text('Last 7 days'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'No boarding records yet — mark attendance in driver mode and it appears here.',
      ),
      findsNothing,
    );
    expect(find.text('1 / 1 students (100.0%)'), findsOneWidget);
    expect(find.text('Boardings: 1'), findsOneWidget);
  });
}
