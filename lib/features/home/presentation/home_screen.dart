import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_localization.dart';
import '../../../core/app_theme.dart';
import '../../admin/data/admin_repository.dart';
import '../../admin/presentation/admin_dashboard_screen.dart';
import '../../alerts/domain/parent_alert_service.dart';
import '../../announcements/data/announcement_repository.dart';
import '../../announcements/presentation/announcements_screen.dart';
import '../../attendance/data/attendance_repository.dart';
import '../../attendance/presentation/driver_mode_screen.dart';
import '../../branding/data/university_profile_repository.dart';
import '../../branding/presentation/university_header.dart';
import '../../pass/data/bus_pass_repository.dart';
import '../../pass/models/bus_pass.dart';
import '../../pass/presentation/digital_pass_screen.dart';
import '../../routes/data/models/bus_route.dart';
import '../../routes/data/repositories/route_repository.dart';
import '../../routes/domain/delay_predictor.dart';
import '../../sos/data/sos_repository.dart';
import '../../sos/presentation/sos_screen.dart';
import '../../map/live_map_screen.dart';
import '../../tickets/data/models/campus_ticket.dart';
import '../../tickets/data/ticket_repository.dart';
import '../../tickets/presentation/qr_scan_screen.dart';
import '../../tickets/presentation/qr_ticket_screen.dart';
import '../../tracking/location_service.dart';
import '../../tracking/presentation/trip_tracking_screen.dart';
import '../../trips/data/trip_history_service.dart';

/// Home screen: the day's routes with predicted delays, the offline ticket,
/// live trip tracking, ticket scanning, the semester bus pass, driver mode
/// with the day's boarding count, and the parent-alerts toggle.
///
/// The bundled sample routes are marked Sample; since v0.12.0 the
/// transport office's own custom routes are shown with them, marked
/// Your route. Predictions learn from trips actually recorded on this
/// device; the alerts toggle enables local notifications on arrival
/// (SMS delivery is still roadmap).
///
/// The language switcher at the top flips the whole app between English
/// and Urdu immediately; the choice is remembered across restarts.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ParentAlertService _alerts = ParentAlertService();
  final TicketRepository _tickets = const TicketRepository();
  final TripHistoryService _history = const TripHistoryService();
  final BusPassRepository _passes = const BusPassRepository();
  final LocationService _location = const LocationService();
  bool _alertsEnabled = false;
  int _recordedTrips = 0;
  BusPass? _pass;
  bool? _gpsAvailable;

  @override
  void initState() {
    super.initState();
    _alerts.alertsEnabled().then((value) {
      if (mounted) setState(() => _alertsEnabled = value);
    });
    _refreshTripCount();
    _refreshPass();
    _refreshGpsStatus();
  }

  Future<void> _refreshTripCount() async {
    final count = await _history.tripCount();
    if (mounted) setState(() => _recordedTrips = count);
  }

  Future<void> _refreshPass() async {
    final pass = await _passes.loadPass();
    if (mounted) setState(() => _pass = pass);
  }

  /// Live GPS status for the "Live map" card. This only checks — it
  /// never requests permission, so opening the home screen does not
  /// pop a location prompt.
  Future<void> _refreshGpsStatus() async {
    final status = await _location.checkStatus();
    if (mounted) {
      setState(() => _gpsAvailable = status == LocationStatus.granted);
    }
  }

  Future<void> _toggleAlerts(bool value) async {
    await _alerts.setAlertsEnabled(value);
    setState(() => _alertsEnabled = value);
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          value ? l10n.parentAlertsOn : l10n.parentAlertsOff,
        ),
      ),
    );
  }

  String _todayLabel(AppLocalizations l10n) {
    return l10n.dateWithWeekday(DateTime.now());
  }

  Future<void> _openTicket(BusRoute route) async {
    final l10n = AppLocalizations.of(context);
    final serial = await _tickets.nextSerial();
    final ticket = CampusTicket.sample(
      routeName: route.name,
      from: route.from,
      to: route.to,
      dateLabel: _todayLabel(l10n),
      seat: '12A',
      serial: serial,
    );
    await _tickets.issueTicket(
      IssuedTicket(
        code: ticket.code,
        routeName: ticket.routeName,
        from: ticket.from,
        to: ticket.to,
        dateLabel: ticket.dateLabel,
        seat: ticket.seat,
      ),
    );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QrTicketScreen(ticket: ticket),
      ),
    );
  }

  Future<void> _startTrip(BusRoute route) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TripTrackingScreen(route: route),
      ),
    );
    await _refreshTripCount();
  }

  void _openScanner() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const QrScanScreen()),
    );
  }

  Future<void> _openPass() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const DigitalPassScreen(),
      ),
    );
    await _refreshPass();
  }

  Future<void> _openAdminDashboard() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const AdminDashboardScreen(),
      ),
    );
    // Counts on the card come from the watched AdminRepository, so they
    // refresh when the dashboard pops — nothing to reload here.
  }

  void _openDriverMode() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const DriverModeScreen()),
    );
  }

  Future<void> _openLiveMap() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const LiveMapScreen()),
    );
    await _refreshGpsStatus();
  }

  void _openSos() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SosScreen()),
    );
  }

  void _openAnnouncements() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const AnnouncementsScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repository = context.watch<RouteRepository>();
    final admin = context.watch<AdminRepository>();
    final attendance = context.watch<AttendanceRepository>();
    final sos = context.watch<SosRepository>();
    final announcements = context.watch<AnnouncementRepository>();
    final universityProfile =
        context.watch<UniversityProfileRepository>().profile;
    final languageService = context.watch<LanguageService>();
    final l10n = languageService.localizations;
    final boardedToday = attendance.boardedTodayCount();
    final activeSos = sos.activeAlert;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.appName)),
      body: ListView(
        padding: const EdgeInsets.all(AppTheme.spacing),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 8,
              ),
              child: Row(
                children: [
                  Text(
                    l10n.languageLabel,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Spacer(),
                  SegmentedButton<AppLanguage>(
                    showSelectedIcon: false,
                    segments: <ButtonSegment<AppLanguage>>[
                      ButtonSegment<AppLanguage>(
                        value: AppLanguage.english,
                        label: Text(AppLanguage.english.nativeName),
                      ),
                      ButtonSegment<AppLanguage>(
                        value: AppLanguage.urdu,
                        label: Text(AppLanguage.urdu.nativeName),
                      ),
                    ],
                    selected: <AppLanguage>{languageService.language},
                    onSelectionChanged: (selection) {
                      languageService.setLanguage(selection.first);
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: UniversityHeader(profile: universityProfile),
            ),
          ),
          const SizedBox(height: 12),
          if (activeSos != null)
            Card(
              color: AppTheme.dangerRed,
              child: ListTile(
                leading: const Icon(
                  Icons.warning_amber,
                  color: Colors.white,
                ),
                title: Text(
                  l10n.sosActiveBanner,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: Icon(
                  AppTheme.forwardChevron(context),
                  color: Colors.white,
                ),
                onTap: _openSos,
              ),
            ),
          if (activeSos != null) const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _openSos,
              icon: const Icon(Icons.sos),
              label: Text(
                l10n.sosEmergency,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.dangerRed,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(56),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: SwitchListTile(
              title: Text(l10n.parentAlertsTitle),
              subtitle: Text(l10n.parentAlertsSubtitle),
              value: _alertsEnabled,
              onChanged: _toggleAlerts,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.badge),
              title: Text(l10n.myBusPass),
              subtitle: Text(
                _pass == null
                    ? l10n.noPassYet
                    : _pass!.isActive
                        ? l10n.passActiveDaysLeft(
                            _pass!.semesterLabel,
                            _pass!.daysLeft,
                          )
                        : l10n.passStatusLine(
                            _pass!.semesterLabel,
                            _pass!.statusLabel,
                          ),
              ),
              trailing: Icon(AppTheme.forwardChevron(context)),
              onTap: _openPass,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.admin_panel_settings),
              title: Text(l10n.transportOffice),
              subtitle: Text(
                admin.busCount == 0 &&
                        admin.driverCount == 0 &&
                        admin.studentCount == 0
                    ? l10n.transportOfficeEmpty
                    : l10n.officeCounts(
                        admin.busCount,
                        admin.driverCount,
                        admin.studentCount,
                      ),
              ),
              trailing: Icon(AppTheme.forwardChevron(context)),
              onTap: _openAdminDashboard,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.directions_bus),
              title: Text(l10n.driverMode),
              subtitle: Text(
                boardedToday == 0
                    ? l10n.driverModeEmpty
                    : l10n.studentsBoardedToday(boardedToday),
              ),
              trailing: Icon(AppTheme.forwardChevron(context)),
              onTap: _openDriverMode,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.map),
              title: Text(l10n.liveMap),
              subtitle: Text(
                _gpsAvailable == null
                    ? l10n.gpsChecking
                    : _gpsAvailable!
                        ? l10n.gpsAvailable
                        : l10n.gpsUnavailable,
              ),
              trailing: Icon(AppTheme.forwardChevron(context)),
              onTap: _openLiveMap,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.campaign),
              title: Text(l10n.announcements),
              subtitle: Text(
                announcements.announcements.isEmpty
                    ? l10n.noAnnouncements
                    : announcements.unreadCount > 0
                        ? l10n.unreadAnnouncements(
                            announcements.unreadCount,
                            announcements.announcements.first.title,
                          )
                        : l10n.allCaughtUp(
                            announcements.announcements.first.title,
                          ),
              ),
              trailing: Icon(AppTheme.forwardChevron(context)),
              onTap: _openAnnouncements,
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _openScanner,
            icon: const Icon(Icons.qr_code_scanner),
            label: Text(l10n.scanTicketConductor),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.todaysRoutes,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            repository.hasCustomRoutes
                ? l10n.routesWithCustomNote
                : l10n.sampleRoutesNote,
          ),
          Text(
            _recordedTrips == 0
                ? l10n.noTripsRecorded
                : l10n.tripsRecorded(_recordedTrips),
          ),
          const SizedBox(height: 12),
          for (final route in repository.routes)
            _RouteCard(
              route: route,
              prediction: repository.predictionFor(route),
              usesRecordedHistory: repository.usesRecordedHistory(route.id),
              onTicket: () => _openTicket(route),
              onStartTrip: () => _startTrip(route),
            ),
        ],
      ),
    );
  }
}

class _RouteCard extends StatelessWidget {
  const _RouteCard({
    required this.route,
    required this.prediction,
    required this.usesRecordedHistory,
    required this.onTicket,
    required this.onStartTrip,
  });

  final BusRoute route;
  final DelayPrediction prediction;
  final bool usesRecordedHistory;
  final VoidCallback onTicket;
  final VoidCallback onStartTrip;

  Color _statusColor(BuildContext context) {
    if (prediction.isDelayed) return AppTheme.dangerRed;
    if (!prediction.isOnTime) return AppTheme.alertAmber;
    return AppTheme.onTimeGreen;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        route.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        route.isCustom
                            ? l10n.customRouteLabel
                            : l10n.sampleRouteLabel,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _statusColor(context).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppTheme.tagRadius),
                  ),
                  child: Text(
                    prediction.label,
                    style: TextStyle(
                      color: _statusColor(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('${route.from} ${AppTheme.routeArrow(context)} ${route.to}'),
            Text(l10n.departs(route.departureLabel)),
            if (usesRecordedHistory)
              Text(
                l10n.predictionFromRecorded,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onTicket,
                    icon: const Icon(Icons.qr_code_2),
                    label: Text(l10n.showMyTicket),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: onStartTrip,
                    icon: const Icon(Icons.navigation),
                    label: Text(l10n.startTrip),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
