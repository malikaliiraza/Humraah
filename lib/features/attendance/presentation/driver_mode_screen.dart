import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_localization.dart';
import '../../../core/app_theme.dart';
import '../../../core/role_gate.dart';
import '../../../core/page_container.dart';
import '../../admin/data/admin_repository.dart';
import '../../auth/auth_service.dart';
import '../../live/live_bus_service.dart';
import '../../tracking/location_service.dart';
import '../../admin/models/admin_student.dart';
import '../../routes/data/models/bus_route.dart';
import '../../routes/data/repositories/route_repository.dart';
import '../../tripsystem/trip_repository.dart';
import '../data/attendance_repository.dart';
import '../models/boarding_record.dart';
import 'driver_scan_screen.dart';
import '../../../core/back_button.dart';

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

  // Live-location sharing for the selected route, so students on the
  // route see this bus on Live Track. Publishing needs Google sign-in
  // (Firestore rules require an authenticated writer).
  final LocationService _location = const LocationService();
  final LiveBusService _liveBuses = const LiveBusService();
  StreamSubscription<LiveLocation>? _shareSubscription;
  bool _sharing = false;
  DateTime? _lastSent;
  DateTime? _lastPublish;
  String? _shareError;

  Future<void> _startSharing(BusRoute route) async {
    final status = await _location.ensurePermission();
    if (!mounted) return;
    if (status != LocationStatus.granted) {
      setState(
          () => _shareError = AppLocalizations.of(context).sharingLocationOff);
      return;
    }
    setState(() {
      _sharing = true;
      _shareError = null;
      _lastSent = null;
      _lastPublish = null;
    });
    final first = await _location.currentPosition();
    if (first != null) await _publish(route, first);
    await _shareSubscription?.cancel();
    _shareSubscription = _location.positionStream().listen(
          (fix) => _publish(route, fix),
          onError: (_) {},
        );
  }

  Future<void> _publish(BusRoute route, LiveLocation fix) async {
    final now = DateTime.now();
    if (_lastPublish != null &&
        now.difference(_lastPublish!) < const Duration(seconds: 5)) {
      return;
    }
    _lastPublish = now;
    String driverName = '';
    try {
      driverName = context.read<AuthService>().displayName ?? '';
    } on ProviderNotFoundException {
      driverName = '';
    }
    await _liveBuses.publishFix(
      routeId: route.id,
      routeName: route.name,
      driverName: driverName,
      latitude: fix.latitude,
      longitude: fix.longitude,
      speedKmh: fix.speedKmh,
    );
    if (mounted) setState(() => _lastSent = DateTime.now());
  }

  Future<void> _stopSharing(BusRoute? route) async {
    await _shareSubscription?.cancel();
    _shareSubscription = null;
    if (route != null) await _liveBuses.stopSharing(route.id);
    if (mounted) {
      setState(() {
        _sharing = false;
        _lastSent = null;
      });
    }
  }

  @override
  void dispose() {
    _shareSubscription?.cancel();
    super.dispose();
  }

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
    AuthService auth;
    try {
      auth = context.watch<AuthService>();
    } on ProviderNotFoundException {
      auth = AuthService.demo(role: UserRole.driver);
    }
    TripRepository tripRepo;
    try {
      tripRepo = context.watch<TripRepository>();
    } on ProviderNotFoundException {
      tripRepo = TripRepository();
    }
    final myTrip = tripRepo.tripById(auth.tripId);
    // A trip driver shares live location for that trip's bus only:
    // the trip is the route (live_buses/{tripId}).
    final routes = <BusRoute>[
      if (myTrip != null)
        BusRoute(
          id: myTrip.tripId,
          name: '${myTrip.routeName} · ${myTrip.busNumber}',
          from: myTrip.from,
          to: myTrip.destination,
          departureMinutes: 480,
          isCustom: true,
        ),
      ...context
          .watch<RouteRepository>()
          .routes
          .where((r) => r.isCustom && r.id != auth.tripId),
    ];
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
        : selectedRoute.id == auth.tripId
            ? [
                for (final a in tripRepo.assignmentsForTrip(selectedRoute.id))
                  if (a.role == UserRole.student)
                    AdminStudent(
                      id: a.assignmentId,
                      name: a.personName,
                      studentId: a.identifier,
                      routeId: selectedRoute.id,
                      routeName: selectedRoute.name,
                    ),
              ]
            : admin.studentsOnRoute(selectedRoute.id);
    final boardedIds = selectedRoute == null
        ? <String>{}
        : attendance.boardedStudentIds(selectedRoute.id, today);
    final boardedCount = selectedRoute == null
        ? 0
        : attendance.boardedCount(selectedRoute.id, today);

    final blocked = roleGateBlock(context,
        allowed: (role) => role.canUseDriverTools, title: l10n.driverMode);
    if (blocked != null) return blocked;
    return Scaffold(
      appBar: AppBar(
          leading: const HumrahBackButton(onDark: true),
          leadingWidth: 96,
          title: Text(l10n.driverMode)),
      body: PageContainer(
          padding: EdgeInsets.zero,
          child: ListView(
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
                          color: boardedCount == students.length &&
                                  students.isNotEmpty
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
                  if (_sharing) _stopSharing(selectedRoute);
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
              const SizedBox(height: 12),
              if (selectedRoute != null) _sharingCard(context, selectedRoute),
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
          )),
    );
  }
}

extension on _DriverModeScreenState {
  Widget _sharingCard(BuildContext context, BusRoute route) {
    final l10n = AppLocalizations.of(context);
    AuthService? auth;
    try {
      auth = context.watch<AuthService>();
    } on ProviderNotFoundException {
      auth = null;
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.share_location, color: AppTheme.primaryTeal),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(l10n.shareLiveLocation,
                      style: Theme.of(context).textTheme.titleMedium),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (!(auth?.isSignedIn ?? false)) ...[
              Text(l10n.sharingNeedsSignIn),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => context.read<AuthService>().signOut(),
                icon: const Icon(Icons.login),
                label: Text(l10n.signInToShare),
              ),
            ] else ...[
              if (!_liveBuses.available) Text(l10n.busSharingNote),
              if (_shareError != null)
                Text(_shareError!,
                    style: const TextStyle(color: AppTheme.dangerRed))
              else if (_sharing)
                Text(
                  _lastSent == null
                      ? l10n.sharingWaitingGps
                      : '${l10n.sharingBusFor(route.name)} • '
                          '${l10n.lastSentAt(l10n.timeLabel(_lastSent!))}',
                  style: const TextStyle(
                      color: AppTheme.onTimeGreen, fontWeight: FontWeight.w600),
                ),
              const SizedBox(height: 12),
              if (_sharing)
                OutlinedButton.icon(
                  onPressed: () => _stopSharing(route),
                  icon: const Icon(Icons.stop_circle_outlined),
                  label: Text(l10n.stopSharingBus),
                )
              else
                ElevatedButton.icon(
                  onPressed: () => _startSharing(route),
                  icon: const Icon(Icons.share_location),
                  label: Text(l10n.startSharingBus),
                ),
            ],
          ],
        ),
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
