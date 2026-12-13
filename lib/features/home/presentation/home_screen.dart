import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_localization.dart';
import '../../../core/app_theme.dart';
import '../../../core/humrah_logo.dart';
import '../../../core/data_scope.dart';
import '../../../core/page_container.dart';
import '../../../core/role_gate.dart';
import '../../admin/data/admin_repository.dart';
import '../../admin/presentation/admin_dashboard_screen.dart';
import '../../announcements/data/announcement_repository.dart';
import '../../attendance/data/attendance_repository.dart';
import '../../attendance/presentation/driver_mode_screen.dart';
import '../../auth/auth_service.dart';
import '../../auth/invites_screen.dart';
import '../../tickets/data/trip_ticket_repository.dart';
import '../../tickets/presentation/trip_ticket_screen.dart';
import '../../workspace/setup_wizard_screen.dart';
import '../../branding/data/university_profile_repository.dart';
import '../../branding/presentation/university_header.dart';
import '../../pass/data/bus_pass_repository.dart';
import '../../pass/models/bus_pass.dart';
import '../../pass/presentation/digital_pass_screen.dart';
import '../../routes/data/repositories/route_repository.dart';
import '../../routes/presentation/route_card.dart';
import '../../sos/data/sos_repository.dart';
import '../../sos/presentation/sos_screen.dart';
import '../../tickets/presentation/qr_scan_screen.dart';

/// Home dashboard: the ہمراہ hero (the one bright moment), university
/// header, live stats from real app data, next departures, quick
/// actions, and plain info sections. The shell provides navigation.
class HomeScreen extends StatefulWidget {
  const HomeScreen({this.onOpenTab, super.key});

  /// Switches the shell tab (1 = Live Track, 2 = Routes, 3 = Alerts).
  final ValueChanged<int>? onOpenTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final BusPassRepository _passes = const BusPassRepository();
  BusPass? _pass;
  Set<String> _ownRouteIds = <String>{};

  @override
  void initState() {
    super.initState();
    _refreshPass();
  }

  Future<void> _refreshPass() async {
    final auth = context.read<AuthService>();
    final pass = await _passes.loadPass();
    if (auth.isDemo) {
      await const TripTicketRepository().ensureDemoTicket();
    }
    final tickets = await const TripTicketRepository().visibleTickets(auth);
    if (mounted) {
      setState(() {
        _pass = pass;
        _ownRouteIds = {
          for (final ticket in tickets) ticket.routeId,
          if (pass != null && pass.isOfficeIssued) pass.routeId,
        };
      });
    }
  }

  void _push(Widget screen) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen))
        .then((_) => _refreshPass());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repository = context.watch<RouteRepository>();
    final admin = context.watch<AdminRepository>();
    final attendance = context.watch<AttendanceRepository>();
    final sos = context.watch<SosRepository>();
    final announcements = context.watch<AnnouncementRepository>();
    final profile = context.watch<UniversityProfileRepository>().profile;
    final auth = context.watch<AuthService>();
    // Student/parent Home shows ONLY their own route departures.
    final routes =
        DataScope.visibleRoutes(auth, [...repository.routes], _ownRouteIds)
          ..sort((a, b) => a.departureMinutes.compareTo(b.departureMinutes));
    final activeSos = sos.activeAlert;
    final boarded = attendance.boardedTodayCount();

    return SingleChildScrollView(
      child: PageContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth > 640;
                    final logo = HumrahLogo(size: wide ? 192 : 160);
                    final text = Column(
                      crossAxisAlignment: wide
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(l10n.signInTitle,
                            textAlign:
                                wide ? TextAlign.start : TextAlign.center,
                            style: Theme.of(context).textTheme.headlineSmall),
                        const SizedBox(height: 8),
                        Text(l10n.signInBody,
                            textAlign:
                                wide ? TextAlign.start : TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium),
                        const SizedBox(height: 16),
                        Wrap(spacing: 12, runSpacing: 8, children: [
                          ElevatedButton.icon(
                            onPressed: () => widget.onOpenTab?.call(1),
                            icon: const Icon(Icons.my_location),
                            label: Text(l10n.navLiveTrack),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => widget.onOpenTab?.call(2),
                            icon: const Icon(Icons.route),
                            label: Text(l10n.navRoutes),
                          ),
                        ]),
                      ],
                    );
                    return wide
                        ? Row(children: [
                            logo,
                            const SizedBox(width: 24),
                            Expanded(child: text),
                          ])
                        : Column(
                            children: [logo, const SizedBox(height: 16), text]);
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: UniversityHeader(profile: profile),
              ),
            ),
            if (activeSos != null) ...[
              const SizedBox(height: 12),
              Card(
                color: AppTheme.dangerRed,
                child: ListTile(
                  leading: const Icon(Icons.warning_amber, color: Colors.white),
                  title: Text(l10n.sosActiveBanner,
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w600)),
                  trailing: Icon(AppTheme.forwardChevron(context),
                      color: Colors.white),
                  onTap: () => _push(const SosScreen()),
                ),
              ),
            ],
            if (auth.isDemo) ...[
              SectionTitle(l10n.demoGuideTitle),
              Card(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(l10n.demoGuideBody),
                      ),
                    ),
                    for (final (label, role, screen)
                        in <(String, UserRole?, Widget?)>[
                      (
                        l10n.demoGuideInvite,
                        UserRole.office,
                        const InvitesScreen()
                      ),
                      (
                        l10n.demoGuidePass,
                        UserRole.office,
                        const DigitalPassScreen()
                      ),
                      (
                        l10n.demoGuideTicket,
                        UserRole.office,
                        const TripTicketScreen()
                      ),
                      (
                        l10n.demoGuideStudent,
                        UserRole.student,
                        const TripTicketScreen()
                      ),
                      (
                        l10n.demoGuideTeacher,
                        UserRole.teacher,
                        const QrScanScreen()
                      ),
                      (
                        l10n.demoGuideParent,
                        UserRole.parent,
                        const TripTicketScreen()
                      ),
                      (l10n.demoGuideSetup, null, const SetupWizardScreen()),
                      (l10n.demoGuideRoute, UserRole.student, null),
                    ])
                      ListTile(
                        leading: const Icon(Icons.play_circle_outline,
                            color: AppTheme.primaryTeal),
                        title: Text(label),
                        trailing: Icon(AppTheme.forwardChevron(context)),
                        onTap: () async {
                          if (role != null) {
                            await context.read<AuthService>().chooseRole(role);
                          }
                          if (!context.mounted) return;
                          if (screen == null) {
                            widget.onOpenTab?.call(2);
                          } else {
                            _push(screen);
                          }
                        },
                      ),
                  ],
                ),
              ),
            ],
            SectionTitle(l10n.dashboardTitle),
            LayoutBuilder(builder: (context, constraints) {
              final columns = constraints.maxWidth > 760 ? 4 : 2;
              final stats = <(String, String)>[
                ('${routes.length}', l10n.routes),
                ('${admin.busCount}', l10n.buses),
                ('$boarded', l10n.boardedToday),
                ('${announcements.unreadCount}', l10n.unreadAlerts),
              ];
              final itemWidth =
                  (constraints.maxWidth - (columns - 1) * 12) / columns;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final (value, label) in stats)
                    SizedBox(
                      width: itemWidth,
                      child: Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(value,
                                  style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.primaryTeal,
                                      fontFeatures: [
                                        FontFeature.tabularFigures()
                                      ])),
                              Text(label,
                                  style: Theme.of(context).textTheme.bodySmall),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            }),
            SectionTitle(l10n.nextDepartures,
                trailing: DataScope.isScoped(auth)
                    ? null
                    : TextButton(
                        onPressed: () => widget.onOpenTab?.call(2),
                        child: Text(l10n.allRoutes))),
            Text(
                repository.hasCustomRoutes
                    ? l10n.routesWithCustomNote
                    : l10n.sampleRoutesNote,
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            for (final route in routes.take(3))
              RouteCard(
                route: route,
                prediction: repository.predictionFor(route),
                usesRecordedHistory: repository.usesRecordedHistory(route.id),
              ),
            SectionTitle(l10n.quickActions),
            LayoutBuilder(builder: (context, constraints) {
              final columns = constraints.maxWidth > 760 ? 3 : 2;
              final role = auth.role ?? UserRole.student;
              // Role gating: students and parents never see transport
              // office, driver mode or scanning here.
              final actions = <(IconData, String, String, VoidCallback)>[
                (
                  Icons.badge,
                  l10n.myBusPass,
                  _pass == null
                      ? l10n.noPassYet
                      : _pass!.isActive
                          ? l10n.passActiveDaysLeft(
                              _pass!.semesterLabel, _pass!.daysLeft)
                          : l10n.passStatusLine(
                              _pass!.semesterLabel, _pass!.statusLabel),
                  () => _push(const DigitalPassScreen()),
                ),
                (
                  Icons.my_location,
                  l10n.navLiveTrack,
                  l10n.howStep2Body,
                  () => widget.onOpenTab?.call(1),
                ),
                (
                  Icons.route,
                  l10n.navRoutes,
                  l10n.howStep1Body,
                  () => widget.onOpenTab?.call(2),
                ),
                if (role.canScanTickets)
                  (
                    Icons.qr_code_scanner,
                    l10n.scanTicketConductor,
                    l10n.howStep3Body,
                    () => _push(const QrScanScreen()),
                  ),
                if (role.canUseDriverTools)
                  (
                    Icons.directions_bus,
                    l10n.driverMode,
                    boarded == 0
                        ? l10n.driverModeEmpty
                        : l10n.studentsBoardedToday(boarded),
                    () => _push(const DriverModeScreen()),
                  ),
                if (role.canUseOfficeTools)
                  (
                    Icons.admin_panel_settings,
                    l10n.transportOffice,
                    admin.busCount == 0 &&
                            admin.driverCount == 0 &&
                            admin.studentCount == 0
                        ? l10n.transportOfficeEmpty
                        : l10n.officeCounts(admin.busCount, admin.driverCount,
                            admin.studentCount),
                    () => _push(const AdminDashboardScreen()),
                  ),
                (
                  Icons.campaign,
                  l10n.announcements,
                  announcements.announcements.isEmpty
                      ? l10n.noAnnouncements
                      : announcements.unreadCount > 0
                          ? l10n.unreadAnnouncements(announcements.unreadCount,
                              announcements.announcements.first.title)
                          : l10n.allCaughtUp(
                              announcements.announcements.first.title),
                  () => widget.onOpenTab?.call(3),
                ),
                (
                  Icons.sos,
                  l10n.sosEmergency,
                  l10n.emergencySeverity,
                  () => _push(const SosScreen()),
                ),
              ];
              final itemWidth =
                  (constraints.maxWidth - (columns - 1) * 12) / columns;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final (icon, title, body, onTap) in actions)
                    SizedBox(
                      width: itemWidth,
                      child: Card(
                        margin: EdgeInsets.zero,
                        child: InkWell(
                          onTap: onTap,
                          borderRadius: BorderRadius.circular(AppTheme.radius),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (icon == Icons.sos)
                                  AppTheme.sosIcon(color: AppTheme.dangerRed)
                                else
                                  Icon(icon, color: AppTheme.primaryTeal),
                                const SizedBox(height: 8),
                                Text(title,
                                    style:
                                        Theme.of(context).textTheme.titleSmall,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis),
                                const SizedBox(height: 4),
                                Text(body,
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            }),
            SectionTitle(l10n.howItWorks),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  _StepRow(
                      number: '1',
                      title: l10n.howStep1,
                      body: l10n.howStep1Body),
                  const Divider(height: 24),
                  _StepRow(
                      number: '2',
                      title: l10n.howStep2,
                      body: l10n.howStep2Body),
                  const Divider(height: 24),
                  _StepRow(
                      number: '3',
                      title: l10n.howStep3,
                      body: l10n.howStep3Body),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(builder: (context, constraints) {
              final cards = <(String, String)>[
                (l10n.forStudents, l10n.forStudentsBody),
                (l10n.forParents, l10n.forParentsBody),
                (l10n.forUniversity, l10n.forUniversityBody),
              ];
              if (constraints.maxWidth <= 760) {
                return Column(children: [
                  for (final (title, body) in cards) ...[
                    _InfoCard(title: title, body: body),
                    const SizedBox(height: 12),
                  ],
                ]);
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < cards.length; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Expanded(
                        child:
                            _InfoCard(title: cards[i].$1, body: cards[i].$2)),
                  ],
                ],
              );
            }),
            const SizedBox(height: 8),
            Center(
              child: Text(
                '${auth.isGuest ? l10n.guestUser : (auth.displayName ?? auth.email ?? '')} • ${l10n.versionLabel}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow(
      {required this.number, required this.title, required this.body});
  final String number;
  final String title;
  final String body;
  @override
  Widget build(BuildContext context) {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      CircleAvatar(
        radius: 16,
        backgroundColor: AppTheme.primaryTeal,
        child: Text(number,
            style: const TextStyle(color: Colors.white, fontSize: 14)),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(body, style: Theme.of(context).textTheme.bodyMedium),
        ]),
      ),
    ]);
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.body});
  final String title;
  final String body;
  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(body, style: Theme.of(context).textTheme.bodyMedium),
        ]),
      ),
    );
  }
}
