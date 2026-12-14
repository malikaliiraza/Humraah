import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/app_localization.dart';
import '../../../core/app_theme.dart';
import '../../../core/role_gate.dart';
import '../../../core/page_container.dart';
import '../../attendance/data/attendance_repository.dart';
import '../../branding/data/university_profile_repository.dart';
import '../../routes/data/repositories/route_repository.dart';
import '../../trips/data/models/recorded_trip.dart';
import '../data/admin_repository.dart';
import '../models/admin_report.dart';
import '../../../core/back_button.dart';

/// Admin reports for the transport office: attendance from the driver's
/// QR boarding records and delays from the trips recorded on this
/// device, per route, for Today, the last 7 days, or all time.
///
/// Everything shown comes from the repositories — routes with no
/// students, boardings or trips still get a row, with "—" where there
/// is nothing to measure, instead of an invented figure. The share
/// action sends the report as CSV through the device share sheet; there
/// is no backend, so cross-device reports are roadmap, not built yet.
class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  ReportPeriod _period = ReportPeriod.today;
  List<RecordedTrip> _trips = <RecordedTrip>[];
  bool _loadingTrips = true;

  @override
  void initState() {
    super.initState();
    _loadTrips();
  }

  Future<void> _loadTrips() async {
    final trips = await context.read<RouteRepository>().recordedTrips();
    if (!mounted) return;
    setState(() {
      _trips = trips;
      _loadingTrips = false;
    });
  }

  AdminReport _buildReport() {
    final attendance = context.read<AttendanceRepository>();
    final admin = context.read<AdminRepository>();
    final routes = context.read<RouteRepository>();
    return AdminReport.build(
      records: attendance.records,
      trips: _trips,
      students: admin.students,
      routes: routes.routes,
      period: _period,
    );
  }

  Future<void> _shareReport() async {
    final report = _buildReport();
    final universityName =
        context.read<UniversityProfileRepository>().profile.name;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: report.toCsv(universityName: universityName),
          subject: 'Humrah admin report',
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).shareFailed),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild when the office's records change; the report itself is
    // recomputed from the repositories on every build.
    context.watch<AttendanceRepository>();
    context.watch<AdminRepository>();
    context.watch<RouteRepository>();

    final l10n = AppLocalizations.of(context);
    final blocked = roleGateBlock(context,
        allowed: (role) => role.canUseOfficeTools, title: l10n.reports);
    if (blocked != null) return blocked;
    return Scaffold(
      appBar: AppBar(
        leading: const HumrahBackButton(onDark: true),
        leadingWidth: 96,
        title: Text(l10n.reports),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: l10n.shareReportCsv,
            onPressed: _shareReport,
          ),
        ],
      ),
      body: _loadingTrips
          ? const Center(child: CircularProgressIndicator())
          : _reportBody(_buildReport()),
    );
  }

  Widget _reportBody(AdminReport report) {
    final l10n = AppLocalizations.of(context);
    return PageContainer(
        padding: EdgeInsets.zero,
        child: ListView(
          padding: const EdgeInsets.all(AppTheme.spacing),
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final period in ReportPeriod.values)
                  ChoiceChip(
                    label: Text(period.label),
                    selected: _period == period,
                    selectedColor: AppTheme.primaryTeal,
                    labelStyle: TextStyle(
                      color: _period == period ? Colors.white : null,
                      fontWeight: _period == period
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                    onSelected: (selected) {
                      if (!selected) return;
                      setState(() => _period = period);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _SummaryCard(
                  label: l10n.boardings,
                  value: '${report.totalBoardings}',
                ),
                const SizedBox(width: 8),
                _SummaryCard(
                  label: l10n.studentsBoarded,
                  value: '${report.uniqueStudentsBoarded}',
                ),
                const SizedBox(width: 8),
                _SummaryCard(
                  label: l10n.onTimePercent,
                  value: l10n.onTimePercentValue(report.overallOnTimePercent),
                ),
                const SizedBox(width: 8),
                _SummaryCard(
                  label: l10n.avgDelay,
                  value: l10n.avgDelayValue(report.overallAverageDelay),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.info_outline),
                title: Text(l10n.reportsStayOnDevice),
                subtitle: Text(l10n.reportsStaySubtitle),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.attendanceByRoute,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (report.totalBoardings == 0)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(l10n.noBoardingRecords),
                ),
              )
            else
              for (final row in report.attendanceRows) _attendanceCard(row),
            const SizedBox(height: 16),
            Text(
              l10n.delaysByRoute,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (report.totalTrips == 0)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(l10n.noTripsRecordedReports),
                ),
              )
            else
              for (final row in report.delayRows) _delayCard(row),
          ],
        ));
  }

  Widget _attendanceCard(RouteAttendanceRow row) {
    final l10n = AppLocalizations.of(context);
    final percent = row.attendancePercent;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              row.routeName,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            if (row.enrolled == 0) ...[
              Text(l10n.zeroStudentsEnrolled),
              Text(l10n.noStudentsEnrolledRoute),
            ] else
              Text(
                l10n.attendancePercentLine(
                  row.uniqueBoarded,
                  row.enrolled,
                  percent!,
                ),
              ),
            const SizedBox(height: 4),
            Text(l10n.boardingsLine(row.boardings)),
            Text(
              l10n.qrManualLine(row.scanBoardings, row.manualBoardings),
            ),
          ],
        ),
      ),
    );
  }

  Widget _delayCard(RouteDelayRow row) {
    final l10n = AppLocalizations.of(context);
    final average = row.averageDelayMinutes;
    final worst = row.worstDelayMinutes;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              row.routeName,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(l10n.tripsOnTimeLine(row.trips, row.onTimeTrips)),
            Text(l10n.avgWorstDelayLine(average, worst)),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Column(
            children: [
              Text(
                value,
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              Text(label, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}
