import '../../attendance/models/boarding_record.dart';
import '../../../core/app_localization.dart';
import '../../routes/data/models/bus_route.dart';
import '../../trips/data/models/recorded_trip.dart';
import '../models/admin_student.dart';

/// The period an admin report covers.
///
/// The start date is inclusive and day-granular: "Today" starts at
/// midnight this morning, "Last 7 days" starts at midnight six days ago
/// (so today plus the six days before it), and "All time" has no lower
/// bound at all.
enum ReportPeriod {
  today,
  last7Days,
  allTime;

  /// Human label shown on the period chips — in the app's current
  /// language. The CSV export keeps the English label (see [AdminReport
  /// .toCsv]) so the file opens cleanly in any spreadsheet.
  String get label {
    final l10n = AppLocalizations.current;
    return switch (this) {
      ReportPeriod.today => l10n.today,
      ReportPeriod.last7Days => l10n.last7Days,
      ReportPeriod.allTime => l10n.allTime,
    };
  }

  /// The first day included in the period, at midnight local time, or
  /// null for [allTime] (no lower bound).
  DateTime? startDate(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return switch (this) {
      ReportPeriod.today => today,
      ReportPeriod.last7Days => today.subtract(const Duration(days: 6)),
      ReportPeriod.allTime => null,
    };
  }
}

/// One route's attendance for a report period.
///
/// [attendancePercent] is null when nobody is enrolled on the route —
/// there is no attendance to measure — rather than a misleading 0%.
class RouteAttendanceRow {
  const RouteAttendanceRow({
    required this.routeId,
    required this.routeName,
    required this.enrolled,
    required this.boardings,
    required this.uniqueBoarded,
    required this.scanBoardings,
    required this.manualBoardings,
    required this.attendancePercent,
  });

  final String routeId;
  final String routeName;

  /// Students the transport office has recorded on this route.
  final int enrolled;

  /// Boarding records in the period (one per student per day at most —
  /// see [AttendanceRepository]).
  final int boardings;

  /// Distinct students who boarded in the period.
  final int uniqueBoarded;

  /// Boardings marked by scanning a pass QR.
  final int scanBoardings;

  /// Boardings marked by the driver tapping the list.
  final int manualBoardings;

  /// [uniqueBoarded] / [enrolled] * 100, rounded to one decimal, or null
  /// when [enrolled] is 0.
  final double? attendancePercent;
}

/// One route's delay record for a report period.
///
/// [averageDelayMinutes] and [worstDelayMinutes] are null when the
/// route has no recorded trips in the period — no trips, no delay to
/// measure.
class RouteDelayRow {
  const RouteDelayRow({
    required this.routeId,
    required this.routeName,
    required this.trips,
    required this.onTimeTrips,
    required this.averageDelayMinutes,
    required this.worstDelayMinutes,
  });

  final String routeId;
  final String routeName;

  /// Trips recorded on this device in the period.
  final int trips;

  /// Trips that left on time ([RecordedTrip.actualDelayMinutes] == 0).
  final int onTimeTrips;

  /// Mean delay in minutes, rounded to one decimal, or null when
  /// [trips] is 0.
  final double? averageDelayMinutes;

  /// Longest single delay in minutes, or null when [trips] is 0.
  final int? worstDelayMinutes;
}

/// Attendance + delay figures for the transport office, computed from
/// the records already on this device: QR boarding records, recorded
/// trips, the office's students and the routes.
///
/// Nothing here invents data — a route with no students, no boardings
/// or no trips still gets a row, with nulls where there is nothing to
/// measure. Use [toCsv] to share the report as a spreadsheet.
class AdminReport {
  AdminReport._({
    required this.period,
    required this.generatedAt,
    required this.attendanceRows,
    required this.delayRows,
    required this.totalBoardings,
    required this.uniqueStudentsBoarded,
    required this.scanBoardings,
    required this.manualBoardings,
    required this.totalTrips,
    required this.onTimeTrips,
    required this.overallAverageDelay,
    required this.overallOnTimePercent,
  });

  /// Builds a report for [period] from the on-device records.
  ///
  /// Boardings count when [BoardingRecord.boardedAt] falls in the
  /// period (from the period start, inclusive, up to [now]); trips
  /// count when their [RecordedTrip.dateIso] day falls in the period.
  /// [now] defaults to [DateTime.now] and exists so tests can pin the
  /// clock.
  factory AdminReport.build({
    required List<BoardingRecord> records,
    required List<RecordedTrip> trips,
    required List<AdminStudent> students,
    required List<BusRoute> routes,
    required ReportPeriod period,
    DateTime? now,
  }) {
    final effectiveNow = now ?? DateTime.now();
    final start = period.startDate(effectiveNow);
    final today = DateTime(
      effectiveNow.year,
      effectiveNow.month,
      effectiveNow.day,
    );

    bool boardingInPeriod(BoardingRecord record) {
      if (start != null && record.boardedAt.isBefore(start)) return false;
      if (start != null && record.boardedAt.isAfter(effectiveNow)) {
        return false;
      }
      return true;
    }

    bool tripInPeriod(RecordedTrip trip) {
      final parsed = DateTime.parse(trip.dateIso);
      final day = DateTime(parsed.year, parsed.month, parsed.day);
      if (start != null && day.isBefore(start)) return false;
      if (start != null && day.isAfter(today)) return false;
      return true;
    }

    final periodRecords =
        records.where(boardingInPeriod).toList(growable: false);
    final periodTrips = trips.where(tripInPeriod).toList(growable: false);

    final sortedRoutes = <BusRoute>[...routes]
      ..sort((a, b) => a.name.compareTo(b.name));

    final attendanceRows = sortedRoutes.map((route) {
      final routeRecords = periodRecords
          .where((record) => record.routeId == route.id)
          .toList(growable: false);
      final enrolled =
          students.where((student) => student.routeId == route.id).length;
      final uniqueBoarded =
          routeRecords.map((record) => record.studentId).toSet().length;
      final scanBoardings =
          routeRecords.where((record) => record.method == 'scan').length;
      return RouteAttendanceRow(
        routeId: route.id,
        routeName: route.name,
        enrolled: enrolled,
        boardings: routeRecords.length,
        uniqueBoarded: uniqueBoarded,
        scanBoardings: scanBoardings,
        manualBoardings: routeRecords.length - scanBoardings,
        attendancePercent:
            enrolled == 0 ? null : _round1(uniqueBoarded / enrolled * 100),
      );
    }).toList(growable: false);

    final delayRows = sortedRoutes.map((route) {
      final routeTrips = periodTrips
          .where((trip) => trip.routeId == route.id)
          .toList(growable: false);
      final onTime =
          routeTrips.where((trip) => trip.actualDelayMinutes == 0).length;
      final totalDelay = routeTrips.fold<int>(
        0,
        (sum, trip) => sum + trip.actualDelayMinutes,
      );
      return RouteDelayRow(
        routeId: route.id,
        routeName: route.name,
        trips: routeTrips.length,
        onTimeTrips: onTime,
        averageDelayMinutes:
            routeTrips.isEmpty ? null : _round1(totalDelay / routeTrips.length),
        worstDelayMinutes: routeTrips.isEmpty
            ? null
            : routeTrips
                .map((trip) => trip.actualDelayMinutes)
                .reduce((a, b) => a > b ? a : b),
      );
    }).toList(growable: false);

    final totalDelay = periodTrips.fold<int>(
      0,
      (sum, trip) => sum + trip.actualDelayMinutes,
    );
    final totalOnTime =
        periodTrips.where((trip) => trip.actualDelayMinutes == 0).length;

    return AdminReport._(
      period: period,
      generatedAt: effectiveNow,
      attendanceRows: attendanceRows,
      delayRows: delayRows,
      totalBoardings: periodRecords.length,
      uniqueStudentsBoarded:
          periodRecords.map((record) => record.studentId).toSet().length,
      scanBoardings:
          periodRecords.where((record) => record.method == 'scan').length,
      manualBoardings:
          periodRecords.where((record) => record.method != 'scan').length,
      totalTrips: periodTrips.length,
      onTimeTrips: totalOnTime,
      overallAverageDelay:
          periodTrips.isEmpty ? null : _round1(totalDelay / periodTrips.length),
      overallOnTimePercent: periodTrips.isEmpty
          ? null
          : _round1(totalOnTime / periodTrips.length * 100),
    );
  }

  /// Rounds to one decimal place, so 2/3 of a delay reads 0.7, not
  /// 0.6666666666666666.
  static double _round1(double value) => (value * 10).round() / 10;

  /// The period this report covers.
  final ReportPeriod period;

  /// When the report was generated (the [now] passed to [build]).
  final DateTime generatedAt;

  /// One row per route, sorted by route name.
  final List<RouteAttendanceRow> attendanceRows;

  /// One row per route, sorted by route name.
  final List<RouteDelayRow> delayRows;

  /// Boarding records in the period, across all routes.
  final int totalBoardings;

  /// Distinct students who boarded in the period, across all routes.
  final int uniqueStudentsBoarded;

  /// Boardings in the period marked by QR scan.
  final int scanBoardings;

  /// Boardings in the period marked by the driver tapping the list.
  final int manualBoardings;

  /// Trips recorded in the period, across all routes.
  final int totalTrips;

  /// Trips in the period that left on time.
  final int onTimeTrips;

  /// Mean delay across all trips in the period, rounded to one decimal,
  /// or null when there are no trips.
  final double? overallAverageDelay;

  /// Share of trips in the period that left on time, rounded to one
  /// decimal, or null when there are no trips.
  final double? overallOnTimePercent;

  /// "yyyy-MM-dd" for [date].
  static String _dateKey(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  /// A CSV cell: route names containing a comma (or a quote) are wrapped
  /// in double quotes, with inner quotes doubled.
  static String _cell(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }

  static String _percentCell(double? percent) {
    return percent == null ? '' : percent.toStringAsFixed(1);
  }

  /// The report as CSV: a title, the university, the period and
  /// generation date, an Attendance section and a Delays section. Share
  /// it with the device share sheet — it opens in any spreadsheet app.
  ///
  /// The CSV is always written in English (headers, section titles and
  /// the period label come from [AppLocalizations.englishInstance]), so
  /// the file stays comparable across phones whatever language the app
  /// is showing.
  String toCsv({required String universityName}) {
    const l10n = AppLocalizations.englishInstance;
    final periodLabel = switch (period) {
      ReportPeriod.today => l10n.today,
      ReportPeriod.last7Days => l10n.last7Days,
      ReportPeriod.allTime => l10n.allTime,
    };
    final lines = <String>[
      'Humrah admin report',
      'University: $universityName',
      'Period: $periodLabel',
      'Generated: ${_dateKey(generatedAt)}',
      '',
      'Attendance',
      'Route,Enrolled students,Students boarded,Attendance %,Boardings,QR scans,Manual marks',
      for (final row in attendanceRows)
        [
          _cell(row.routeName),
          '${row.enrolled}',
          '${row.uniqueBoarded}',
          _percentCell(row.attendancePercent),
          '${row.boardings}',
          '${row.scanBoardings}',
          '${row.manualBoardings}',
        ].join(','),
      '',
      'Delays',
      'Route,Trips,On time,Average delay (min),Worst delay (min)',
      for (final row in delayRows)
        [
          _cell(row.routeName),
          '${row.trips}',
          '${row.onTimeTrips}',
          row.averageDelayMinutes == null
              ? ''
              : row.averageDelayMinutes!.toStringAsFixed(1),
          row.worstDelayMinutes == null ? '' : '${row.worstDelayMinutes}',
        ].join(','),
    ];
    return lines.join('\n');
  }
}
