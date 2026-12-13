import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_localization.dart';
import '../../../core/app_theme.dart';
import '../../../core/page_container.dart';
import '../../announcements/data/announcement_repository.dart';
import '../../announcements/models/announcement.dart';
import '../../announcements/presentation/announcements_screen.dart';
import '../../auth/auth_service.dart';
import '../../routes/data/repositories/route_repository.dart';
import '../../routes/domain/delay_predictor.dart';
import '../../sos/data/sos_repository.dart';
import '../../sos/models/sos_alert.dart';
import '../../sos/presentation/sos_screen.dart';
import '../../tickets/data/trip_ticket_repository.dart';
import '../../tickets/domain/trip_ticket.dart';
import '../domain/parent_alert_service.dart';

enum _Severity { info, delay, emergency }

class _AlertItem {
  const _AlertItem({
    required this.severity,
    required this.title,
    required this.body,
    required this.timeLabel,
    this.unread = false,
    this.onTap,
  });

  final _Severity severity;
  final String title;
  final String body;
  final String timeLabel;
  final bool unread;
  final VoidCallback? onTap;
}

/// Alerts centre: announcements, per-route delay alerts from real
/// predictions, SOS status, and the parent-alerts toggle, in one feed
/// with severity colours and mark-all-read.
class AlertsCentreScreen extends StatefulWidget {
  const AlertsCentreScreen({super.key});

  @override
  State<AlertsCentreScreen> createState() => _AlertsCentreScreenState();
}

class _AlertsCentreScreenState extends State<AlertsCentreScreen> {
  final ParentAlertService _alerts = ParentAlertService();
  bool _alertsEnabled = false;
  List<DuplicateScanAlert> _duplicateAlerts = <DuplicateScanAlert>[];

  @override
  void initState() {
    super.initState();
    // Opening Alerts clears the unread badge and dots.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AnnouncementRepository>().markAllRead();
    });
    const TripTicketRepository().alerts().then((value) {
      if (mounted) setState(() => _duplicateAlerts = value);
    });
    _alerts.alertsEnabled().then((value) {
      if (mounted) setState(() => _alertsEnabled = value);
    });
  }

  Future<void> _toggle(bool value) async {
    await _alerts.setAlertsEnabled(value);
    if (!mounted) return;
    setState(() => _alertsEnabled = value);
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(value ? l10n.parentAlertsOn : l10n.parentAlertsOff)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final announcements = context.watch<AnnouncementRepository>();
    final routes = context.watch<RouteRepository>();
    final sos = context.watch<SosRepository>();
    final unreadIds =
        announcements.unreadAnnouncements.map((a) => a.id).toSet();

    final items = <_AlertItem>[];
    // Duplicate ticket scans alert teacher/admin here too.
    final role = context.watch<AuthService>().role;
    if (role == UserRole.teacher || role == UserRole.office) {
      for (final alert in _duplicateAlerts) {
        items.add(_AlertItem(
          severity: _Severity.emergency,
          title: l10n.duplicateAlertsTitle,
          body: l10n.scanTicketDuplicateAlert(alert.studentName,
              alert.studentId, l10n.relativeLabel(alert.scannedAt)),
          timeLabel: alert.ticketId,
          unread: true,
        ));
      }
    }
    final activeSos = sos.activeAlert;
    if (activeSos != null) {
      items.add(_AlertItem(
        severity: _Severity.emergency,
        title: l10n.sosActiveBanner,
        body:
            '${activeSos.reason.label}${activeSos.routeName == null ? '' : ' • ${activeSos.routeName}'}',
        timeLabel: l10n.relativeLabel(activeSos.triggeredAt),
        unread: true,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const SosScreen()),
        ),
      ));
    }
    final announcedDelayRoutes = <String>{
      for (final a in announcements.announcements)
        if (a.kind == AnnouncementKind.delay && a.routeId != null) a.routeId!,
    };
    for (final route in routes.routes) {
      final prediction = routes.predictionFor(route);
      // One delay value per route: a delay announcement for the route
      // replaces the generated estimate, never duplicates it. And a
      // delay only alerts near the departure time.
      if (!prediction.isOnTime &&
          delayBadgeRelevant(route, DateTime.now()) &&
          !announcedDelayRoutes.contains(route.id)) {
        items.add(_AlertItem(
          severity: _Severity.delay,
          title: l10n.delayAlertTitle(route.name),
          body: l10n.delayAlertBody(prediction.predictedDelayMinutes),
          timeLabel: l10n.departs(route.departureLabel),
        ));
      }
    }
    final seenIds = <String>{};
    for (final announcement in announcements.announcements) {
      if (!seenIds.add(announcement.id)) continue;
      items.add(_AlertItem(
        severity: switch (announcement.kind) {
          AnnouncementKind.urgent => _Severity.emergency,
          AnnouncementKind.delay => _Severity.delay,
          _ => _Severity.info,
        },
        title: announcement.title,
        body: announcement.body,
        timeLabel: l10n.relativeLabel(announcement.postedAt),
        unread: unreadIds.contains(announcement.id),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const AnnouncementsScreen()),
        ),
      ));
    }

    return SingleChildScrollView(
      child: PageContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(l10n.alertsCentre,
                      style: Theme.of(context).textTheme.headlineSmall),
                ),
                if (announcements.unreadCount > 0)
                  TextButton.icon(
                    onPressed: announcements.markAllRead,
                    icon: const Icon(Icons.done_all),
                    label: Text(l10n.markAllRead),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(l10n.alertsIntro,
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 16),
            if (context.watch<AuthService>().role == UserRole.parent) ...[
              Card(
                child: SwitchListTile(
                  title: Text(l10n.parentAlertsTitle),
                  subtitle: Text(l10n.parentAlertsSubtitle),
                  value: _alertsEnabled,
                  onChanged: _toggle,
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (items.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Icon(Icons.notifications_none, size: 36),
                      const SizedBox(height: 12),
                      Text(l10n.noAlerts,
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(l10n.noAlertsBody, textAlign: TextAlign.center),
                    ],
                  ),
                ),
              )
            else
              for (final item in items) _AlertCard(item: item),
          ],
        ),
      ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.item});

  final _AlertItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (color, icon, label) = switch (item.severity) {
      _Severity.info => (AppTheme.primaryTeal, Icons.info, l10n.infoSeverity),
      _Severity.delay => (
          AppTheme.alertAmber,
          Icons.schedule,
          l10n.delaySeverity
        ),
      _Severity.emergency => (
          AppTheme.dangerRed,
          Icons.warning_amber,
          l10n.emergencySeverity
        ),
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: color.withValues(alpha: 0.12),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: TextStyle(
                              fontWeight: item.unread
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        if (item.unread)
                          Container(
                            width: 10,
                            height: 10,
                            decoration: const BoxDecoration(
                              color: AppTheme.amberBright,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(item.body,
                        style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 8),
                    Text('$label • ${item.timeLabel}',
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
