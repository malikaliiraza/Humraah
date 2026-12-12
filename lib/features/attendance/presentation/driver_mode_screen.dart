import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_localization.dart';
import '../../../core/app_theme.dart';
import '../../admin/data/admin_repository.dart';
import '../../admin/models/admin_student.dart';
import '../../routes/data/models/bus_route.dart';
import '../../routes/data/repositories/route_repository.dart';
import '../data/attendance_repository.dart';
import '../models/boarding_record.dart';
import 'driver_scan_screen.dart';

/// Driver mode: mark the students boarding this route today.
///
/// The driver picks a route, sees the students the transport office
/// recorded for it, and taps a row — or scans the student's pass QR — to
/// mark them boarded. A boarded row shows a green check and the boarding
/// time; tapping it again asks before removing the record, so a mistaken
/// tap can be undone. When the office has recorded no students for the
/// route, the screen says so honestly instead of inventing a list.
///
/// Attendance is recorded on this device only. There is no driver login
/// yet — anyone holding the phone can open this screen — and no sync to
/// another phone; both are roadmap.
class DriverModeScreen extends StatefulWidget {
  const DriverModeScreen({super.key});

  @override
  State<DriverModeScreen> createState() => _DriverModeScreenState();
}

class _DriverModeScreenState extends State<DriverModeScreen> {
  String? _selectedRouteId;

  String _todayLabel(AppLocalizations l10n) {
    return l10n.dateWithWeekday(DateTime.now());
  }

  String _timeLabel(DateTime date) {
    return AppLocalizations.current.timeLabel(date);
  }

  Future<void> _toggleBoarded(
    AdminStudent student,
    BusRoute route,
    BoardingRecord? existing,
  ) async {
    final attendance = context.read<AttendanceRepository>();
    if (existing != null) {
      final l10n = AppLocalizations.of(context);
      final remove = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.removeBoardingTitle),
          content: Text(
            l10n.removeBoardingBody(
              student.name,
              _timeLabel(existing.boardedAt),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.keep),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.remove),
            ),
          ],
        ),
      );
      if (remove == true) {
        await attendance.unmarkBoarded(
          student.studentId,
          route.id,
          DateTime.now(),
        );
      }
      return;
    }
    await attendance.markBoarded(
      BoardingRecord(
        id: attendance.nextId(),
        studentId: student.studentId,
        studentName: student.name,
        routeId: route.id,
        boardedAt: DateTime.now(),
        method: 'manual',
      ),
    );
  }

  void _openScanner(BusRoute route) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DriverScanScreen(route: route),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final routes = context.watch<RouteRepository>().routes;
    final admin = context.watch<AdminRepository>();
    final attendance = context.watch<AttendanceRepository>();
    final today = DateTime.now();
    final l10n = AppLocalizations.of(context);

    // Default to the first route; the driver can switch with the picker.
    final selectedRoute = _selectedRouteId == null
        ? (routes.isEmpty ? null : routes.first)
        : routes.firstWhere(
            (route) => route.id == _selectedRouteId,
            orElse: () => routes.first,
          );
    final students = selectedRoute == null
        ? <AdminStudent>[]
        : admin.studentsOnRoute(selectedRoute.id);
    final boardedIds = selectedRoute == null
        ? <String>{}
        : attendance.boardedStudentIds(selectedRoute.id, today);
    final boardedCount = selectedRoute == null
        ? 0
        : attendance.boardedCount(selectedRoute.id, today);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.driverMode)),
      body: ListView(
        padding: const EdgeInsets.all(AppTheme.spacing),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _todayLabel(l10n),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    selectedRoute == null
                        ? l10n.noRoutesAvailable
                        : l10n.boardedOfTotal(
                            boardedCount,
                            students.length,
                          ),
                    style: TextStyle(
                      color:
                          boardedCount == students.length && students.isNotEmpty
                              ? AppTheme.onTimeGreen
                              : null,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: selectedRoute?.id,
            decoration: InputDecoration(
              labelText: l10n.route,
              border: const OutlineInputBorder(),
            ),
            items: <DropdownMenuItem<String>>[
              for (final route in routes)
                DropdownMenuItem<String>(
                  value: route.id,
                  child: Text(route.name),
                ),
            ],
            onChanged: (value) {
              setState(() => _selectedRouteId = value);
            },
          ),
          const SizedBox(height: 12),
          if (selectedRoute != null)
            ElevatedButton.icon(
              onPressed: () => _openScanner(selectedRoute),
              icon: const Icon(Icons.qr_code_scanner),
              label: Text(l10n.scanPassQr),
            ),
          const SizedBox(height: 16),
          if (selectedRoute == null)
            Text(l10n.noRoutesAvailable)
          else if (students.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  l10n.noStudentsForRoute(selectedRoute.name),
                ),
              ),
            )
          else
            for (final student in students)
              _StudentRow(
                student: student,
                record: attendance.recordFor(
                  student.studentId,
                  selectedRoute.id,
                  today,
                ),
                isBoarded: boardedIds.contains(student.studentId),
                timeLabel: _timeLabel,
                onTap: () async {
                  await _toggleBoarded(
                    student,
                    selectedRoute,
                    attendance.recordFor(
                      student.studentId,
                      selectedRoute.id,
                      today,
                    ),
                  );
                },
              ),
          const SizedBox(height: 16),
          Text(
            l10n.attendanceOnDeviceOnly,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _StudentRow extends StatelessWidget {
  const _StudentRow({
    required this.student,
    required this.record,
    required this.isBoarded,
    required this.timeLabel,
    required this.onTap,
  });

  final AdminStudent student;
  final BoardingRecord? record;
  final bool isBoarded;
  final String Function(DateTime date) timeLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final boardedRecord = record;
    final l10n = AppLocalizations.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          isBoarded ? Icons.check_circle : Icons.radio_button_unchecked,
          color: isBoarded ? AppTheme.onTimeGreen : null,
        ),
        title: Text(student.name),
        subtitle: Text('${student.studentId} • ${student.feeLabel}'),
        trailing: isBoarded && boardedRecord != null
            ? Text(
                l10n.boardedAt(timeLabel(boardedRecord.boardedAt)),
                style: const TextStyle(
                  color: AppTheme.onTimeGreen,
                  fontWeight: FontWeight.w600,
                ),
              )
            : Text(l10n.board),
        onTap: onTap,
      ),
    );
  }
}
