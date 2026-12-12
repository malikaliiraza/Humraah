import 'package:flutter_test/flutter_test.dart';
import 'package:saferide_campus/features/admin/models/admin_report.dart';
import 'package:saferide_campus/features/admin/models/admin_student.dart';
import 'package:saferide_campus/features/attendance/models/boarding_record.dart';
import 'package:saferide_campus/features/routes/data/models/bus_route.dart';
import 'package:saferide_campus/features/trips/data/models/recorded_trip.dart';

void main() {
  // Pinned clock: Wednesday 9 December 2026, midday.
  final now = DateTime(2026, 12, 9, 12, 0);

  const routeA = BusRoute(
    id: 'route-a',
    name: 'Route A',
    from: 'City Centre',
    to: 'Main Campus',
    departureMinutes: 450,
  );
  const routeB = BusRoute(
    id: 'route-b',
    name: 'Route B',
    from: 'Railway Station',
    to: 'Main Campus',
    departureMinutes: 480,
  );
  const routeComma = BusRoute(
    id: 'route-c',
    name: 'Route C, North',
    from: 'North Town',
    to: 'Main Campus',
    departureMinutes: 510,
  );

  const routes = <BusRoute>[routeB, routeA];

  AdminStudent student(String id, String routeId) {
    return AdminStudent(
      id: 'STU-$id',
      name: 'Student $id',
      studentId: id,
      routeId: routeId,
      routeName: routeId == 'route-a' ? 'Route A' : 'Route B',
    );
  }

  BoardingRecord boarding({
    required String studentId,
    String routeId = 'route-a',
    required DateTime boardedAt,
    String method = 'manual',
  }) {
    return BoardingRecord(
      id: 'BRD-$studentId-${boardedAt.day}',
      studentId: studentId,
      studentName: 'Student $studentId',
      routeId: routeId,
      boardedAt: boardedAt,
      method: method,
    );
  }

  RecordedTrip trip({
    String routeId = 'route-a',
    required String dateIso,
    required int delay,
  }) {
    return RecordedTrip(
      routeId: routeId,
      dateIso: dateIso,
      scheduledDepartureMinutes: 450,
      actualDelayMinutes: delay,
    );
  }

  AdminReport build({
    List<BoardingRecord> records = const <BoardingRecord>[],
    List<RecordedTrip> trips = const <RecordedTrip>[],
    List<AdminStudent> students = const <AdminStudent>[],
    List<BusRoute> routesArg = routes,
    ReportPeriod period = ReportPeriod.allTime,
  }) {
    return AdminReport.build(
      records: records,
      trips: trips,
      students: students,
      routes: routesArg,
      period: period,
      now: now,
    );
  }

  group('ReportPeriod', () {
    test('labels are human readable', () {
      expect(ReportPeriod.today.label, 'Today');
      expect(ReportPeriod.last7Days.label, 'Last 7 days');
      expect(ReportPeriod.allTime.label, 'All time');
    });

    test('start dates: today is midnight, last 7 days is six days back', () {
      expect(ReportPeriod.today.startDate(now), DateTime(2026, 12, 9));
      expect(
        ReportPeriod.last7Days.startDate(now),
        DateTime(2026, 12, 3),
      );
      expect(ReportPeriod.allTime.startDate(now), isNull);
    });
  });

  group('period filtering', () {
    final records = <BoardingRecord>[
      boarding(studentId: 'S1', boardedAt: DateTime(2026, 12, 9, 7, 42)),
      boarding(studentId: 'S2', boardedAt: DateTime(2026, 12, 8, 7, 42)),
      // Exactly at the last-7-days boundary: included.
      boarding(studentId: 'S3', boardedAt: DateTime(2026, 12, 3, 0, 0)),
      // Eight days ago: outside the last 7 days.
      boarding(studentId: 'S4', boardedAt: DateTime(2026, 12, 1, 7, 42)),
    ];
    final trips = <RecordedTrip>[
      trip(dateIso: '2026-12-09', delay: 0),
      trip(dateIso: '2026-12-08', delay: 5),
      trip(dateIso: '2026-12-01', delay: 9),
    ];

    test('today keeps only today', () {
      final report = build(
        records: records,
        trips: trips,
        period: ReportPeriod.today,
      );
      expect(report.totalBoardings, 1);
      expect(report.totalTrips, 1);
      expect(report.overallAverageDelay, 0.0);
    });

    test('last 7 days keeps the boundary day, drops 8 days ago', () {
      final report = build(
        records: records,
        trips: trips,
        period: ReportPeriod.last7Days,
      );
      expect(report.totalBoardings, 3);
      expect(report.totalTrips, 2);
      expect(report.overallAverageDelay, 2.5);
    });

    test('all time keeps everything', () {
      final report = build(
        records: records,
        trips: trips,
        period: ReportPeriod.allTime,
      );
      expect(report.totalBoardings, 4);
      expect(report.totalTrips, 3);
      expect(report.overallAverageDelay, 4.7);
    });
  });

  group('attendance', () {
    final students = <AdminStudent>[
      student('S1', 'route-a'),
      student('S2', 'route-a'),
      student('S3', 'route-a'),
      student('S4', 'route-a'),
      student('S5', 'route-b'),
      student('S6', 'route-b'),
    ];

    test('attendance percent is unique boarded over enrolled', () {
      final report = build(
        students: students,
        records: <BoardingRecord>[
          boarding(studentId: 'S1', boardedAt: DateTime(2026, 12, 9, 7, 40)),
          boarding(studentId: 'S2', boardedAt: DateTime(2026, 12, 9, 7, 41)),
          boarding(studentId: 'S3', boardedAt: DateTime(2026, 12, 9, 7, 42)),
        ],
      );
      final rowA = report.attendanceRows.firstWhere(
        (row) => row.routeId == 'route-a',
      );
      expect(rowA.enrolled, 4);
      expect(rowA.uniqueBoarded, 3);
      expect(rowA.boardings, 3);
      expect(rowA.attendancePercent, 75.0);
      final rowB = report.attendanceRows.firstWhere(
        (row) => row.routeId == 'route-b',
      );
      expect(rowB.enrolled, 2);
      expect(rowB.uniqueBoarded, 0);
      expect(rowB.attendancePercent, 0.0);
    });

    test('enrolled == 0 gives a null attendance percent, not 0', () {
      final report = build(students: students);
      final rowB = report.attendanceRows.firstWhere(
        (row) => row.routeId == 'route-b',
      );
      // Route B has students here, so use a route with none enrolled.
      expect(rowB.attendancePercent, 0.0);

      final noStudents = build();
      for (final row in noStudents.attendanceRows) {
        expect(row.enrolled, 0);
        expect(row.attendancePercent, isNull);
      }
    });

    test('same student boarding twice counts once for unique boarded', () {
      final report = build(
        students: students,
        records: <BoardingRecord>[
          boarding(studentId: 'S1', boardedAt: DateTime(2026, 12, 9, 7, 40)),
          boarding(studentId: 'S1', boardedAt: DateTime(2026, 12, 8, 7, 40)),
          boarding(studentId: 'S2', boardedAt: DateTime(2026, 12, 9, 7, 41)),
        ],
      );
      expect(report.uniqueStudentsBoarded, 2);
      final rowA = report.attendanceRows.firstWhere(
        (row) => row.routeId == 'route-a',
      );
      expect(rowA.boardings, 3);
      expect(rowA.uniqueBoarded, 2);
      expect(rowA.attendancePercent, 50.0);
    });

    test('scan and manual boardings are split per route and in total', () {
      final report = build(
        students: students,
        records: <BoardingRecord>[
          boarding(
            studentId: 'S1',
            boardedAt: DateTime(2026, 12, 9, 7, 40),
            method: 'scan',
          ),
          boarding(
            studentId: 'S2',
            boardedAt: DateTime(2026, 12, 9, 7, 41),
            method: 'manual',
          ),
          boarding(
            studentId: 'S5',
            routeId: 'route-b',
            boardedAt: DateTime(2026, 12, 9, 7, 42),
            method: 'scan',
          ),
        ],
      );
      expect(report.scanBoardings, 2);
      expect(report.manualBoardings, 1);
      final rowA = report.attendanceRows.firstWhere(
        (row) => row.routeId == 'route-a',
      );
      expect(rowA.scanBoardings, 1);
      expect(rowA.manualBoardings, 1);
      final rowB = report.attendanceRows.firstWhere(
        (row) => row.routeId == 'route-b',
      );
      expect(rowB.scanBoardings, 1);
      expect(rowB.manualBoardings, 0);
    });

    test('rows cover all routes, sorted by route name', () {
      final report = build(students: students);
      expect(
        report.attendanceRows.map((row) => row.routeName).toList(),
        <String>['Route A', 'Route B'],
      );
    });
  });

  group('delays', () {
    test('on-time count, average to one decimal, and worst delay', () {
      final report = build(
        trips: <RecordedTrip>[
          trip(dateIso: '2026-12-09', delay: 0),
          trip(dateIso: '2026-12-08', delay: 5),
          trip(dateIso: '2026-12-07', delay: 8),
          trip(routeId: 'route-b', dateIso: '2026-12-09', delay: 0),
        ],
      );
      expect(report.totalTrips, 4);
      expect(report.onTimeTrips, 2);
      expect(report.overallOnTimePercent, 50.0);
      // (0 + 5 + 8) / 3 = 4.333… → 4.3.
      final rowA = report.delayRows.firstWhere(
        (row) => row.routeId == 'route-a',
      );
      expect(rowA.trips, 3);
      expect(rowA.onTimeTrips, 1);
      expect(rowA.averageDelayMinutes, 4.3);
      expect(rowA.worstDelayMinutes, 8);
      final rowB = report.delayRows.firstWhere(
        (row) => row.routeId == 'route-b',
      );
      expect(rowB.trips, 1);
      expect(rowB.onTimeTrips, 1);
      expect(rowB.averageDelayMinutes, 0.0);
      expect(rowB.worstDelayMinutes, 0);
      expect(report.overallAverageDelay, 3.3);
    });

    test('rows cover all routes, sorted by route name', () {
      final report = build();
      expect(
        report.delayRows.map((row) => row.routeName).toList(),
        <String>['Route A', 'Route B'],
      );
    });
  });

  group('empty inputs', () {
    test('all totals are zero and all averages are null', () {
      final report = build();
      expect(report.totalBoardings, 0);
      expect(report.uniqueStudentsBoarded, 0);
      expect(report.scanBoardings, 0);
      expect(report.manualBoardings, 0);
      expect(report.totalTrips, 0);
      expect(report.onTimeTrips, 0);
      expect(report.overallAverageDelay, isNull);
      expect(report.overallOnTimePercent, isNull);
      for (final row in report.attendanceRows) {
        expect(row.boardings, 0);
        expect(row.attendancePercent, isNull);
      }
      for (final row in report.delayRows) {
        expect(row.trips, 0);
        expect(row.averageDelayMinutes, isNull);
        expect(row.worstDelayMinutes, isNull);
      }
    });

    test('CSV still has its title and both section headers', () {
      final csv =
          build().toCsv(universityName: 'Riphah International University');
      expect(csv, contains('Humrah admin report'));
      expect(csv, contains('University: Riphah International University'));
      expect(csv, contains('Period: All time'));
      expect(csv, contains('Generated: 2026-12-09'));
      expect(csv, contains('Attendance'));
      expect(
        csv,
        contains(
          'Route,Enrolled students,Students boarded,Attendance %,Boardings,QR scans,Manual marks',
        ),
      );
      expect(csv, contains('Delays'));
      expect(
        csv,
        contains('Route,Trips,On time,Average delay (min),Worst delay (min)'),
      );
      // Empty rows still list every route with zeros and blank averages.
      expect(csv, contains('Route A,0,0,,0,0,0'));
      expect(csv, contains('Route A,0,0,,'));
    });
  });

  group('CSV', () {
    test('data rows carry the computed figures', () {
      final csv = build(
        students: <AdminStudent>[
          student('S1', 'route-a'),
          student('S2', 'route-a'),
          student('S3', 'route-a'),
          student('S4', 'route-a'),
        ],
        records: <BoardingRecord>[
          boarding(
            studentId: 'S1',
            boardedAt: DateTime(2026, 12, 9, 7, 40),
            method: 'scan',
          ),
          boarding(studentId: 'S2', boardedAt: DateTime(2026, 12, 9, 7, 41)),
          boarding(studentId: 'S3', boardedAt: DateTime(2026, 12, 9, 7, 42)),
        ],
        trips: <RecordedTrip>[
          trip(dateIso: '2026-12-09', delay: 0),
          trip(dateIso: '2026-12-08', delay: 5),
        ],
        period: ReportPeriod.today,
      ).toCsv(universityName: 'Riphah International University');
      expect(csv, contains('University: Riphah International University'));
      expect(csv, contains('Period: Today'));
      expect(csv, contains('Route A,4,3,75.0,3,1,2'));
      expect(csv, contains('Route A,1,1,0.0,0'));
    });

    test('route names containing a comma are quoted', () {
      final csv = build(
        routesArg: <BusRoute>[routeComma],
        period: ReportPeriod.allTime,
      ).toCsv(universityName: 'Riphah International University');
      expect(csv, contains('"Route C, North",0,0,,0,0,0'));
      expect(csv, contains('"Route C, North",0,0,,'));
    });
  });
}
