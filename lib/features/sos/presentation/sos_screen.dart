import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/app_localization.dart';
import '../../../core/app_theme.dart';
import '../../../core/page_container.dart';
import '../../routes/data/models/bus_route.dart';
import '../../routes/data/repositories/route_repository.dart';
import '../../tracking/location_service.dart';
import '../data/sos_repository.dart';
import '../domain/sos_notification_service.dart';
import '../models/sos_alert.dart';
import '../../../core/back_button.dart';

/// SOS emergency screen: a big red button that raises an alert.
///
/// Tapping the button opens a confirm sheet — the student picks a reason,
/// optionally a route and a name, and sends. The phone's GPS position is
/// captured best-effort: when GPS fails the alert still goes out, with
/// the localized "Location unavailable" shown honestly. While an alert is
/// active the screen shows it with its reason, route, time, location and
/// elapsed time, plus Cancel (with a confirm) and Resolve. Below is the
/// alert history, newest first.
///
/// The alert is recorded on this device and shown as a notification here.
/// Sending it to the university or a parent's own phone needs a backend —
/// roadmap.
class SosScreen extends StatefulWidget {
  const SosScreen({super.key});

  @override
  State<SosScreen> createState() => _SosScreenState();
}

class _SosScreenState extends State<SosScreen> {
  final SosNotificationService _notifications = SosNotificationService();
  final LocationService _location = const LocationService();
  Timer? _elapsedTimer;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    // Refresh the "Xm ago" label while an alert is active.
    _elapsedTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    super.dispose();
  }

  String _elapsedLabel(DateTime from, AppLocalizations l10n) {
    final minutes = DateTime.now().difference(from).inMinutes;
    if (minutes < 1) return l10n.justNow;
    if (minutes == 1) return l10n.minutesAgo(1);
    return l10n.minutesAgo(minutes);
  }

  Future<void> _openConfirmSheet() async {
    final routes = context.read<RouteRepository>().routes;
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _SosConfirmSheet(
        routes: routes,
        sending: _sending,
        onSend: ({
          required SosReason reason,
          String? routeId,
          String? routeName,
          required String studentName,
          String? note,
        }) async {
          await _sendSos(
            reason: reason,
            routeId: routeId,
            routeName: routeName,
            studentName: studentName,
            note: note,
          );
          if (sheetContext.mounted) {
            Navigator.of(sheetContext).pop(true);
          }
        },
      ),
    );
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).sosRaisedSnack)),
      );
    }
  }

  Future<void> _sendSos({
    required SosReason reason,
    String? routeId,
    String? routeName,
    required String studentName,
    String? note,
  }) async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      // Best-effort GPS: null when permission is denied or there is no
      // fix — the alert still goes out, without a position.
      final position = await _location.currentPosition();
      if (!mounted) return;
      final repository = context.read<SosRepository>();
      final alert = await repository.triggerAlert(
        reason: reason,
        studentName: studentName,
        routeId: routeId,
        routeName: routeName,
        note: note,
        latitude: position?.latitude,
        longitude: position?.longitude,
      );
      await _notifications.notifySos(alert);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _cancelAlert(SosAlert alert) async {
    final l10n = AppLocalizations.of(context);
    final cancel = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.sosCancelTitle),
        content: Text(
          l10n.sosCancelBody(
            alert.reason.label.toLowerCase(),
            l10n.timeLabel(alert.triggeredAt),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.sosKeepAlert),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.sosYesCancel),
          ),
        ],
      ),
    );
    if (cancel == true && mounted) {
      await context.read<SosRepository>().cancelAlert(alert.id);
    }
  }

  Future<void> _resolveAlert(SosAlert alert) async {
    await context.read<SosRepository>().resolveAlert(alert.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).sosResolvedSnack)),
    );
  }

  Color _statusColor(SosStatus status) {
    switch (status) {
      case SosStatus.active:
        return AppTheme.dangerRed;
      case SosStatus.resolved:
        return AppTheme.onTimeGreen;
      case SosStatus.cancelled:
        return AppTheme.inkMuted;
    }
  }

  Future<void> _callEmergency(String number) async {
    final uri = Uri(scheme: 'tel', path: number);
    try {
      if (await launchUrl(uri)) return;
    } catch (_) {
      // Fall through to copying the number.
    }
    await Clipboard.setData(ClipboardData(text: number));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(number)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sos = context.watch<SosRepository>();
    final active = sos.activeAlert;
    final history = sos.history;
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
          leading: const HumrahBackButton(onDark: true),
          leadingWidth: 96,
          title: Text(l10n.sosEmergency)),
      body: PageContainer(
          padding: EdgeInsets.zero,
          child: ListView(
            padding: const EdgeInsets.all(AppTheme.spacing),
            children: [
              if (active != null)
                _ActiveAlertCard(
                  alert: active,
                  timeLabel: l10n.timeLabel(active.triggeredAt),
                  elapsedLabel: _elapsedLabel(active.triggeredAt, l10n),
                  onCancel: () => _cancelAlert(active),
                  onResolve: () => _resolveAlert(active),
                )
              else
                SizedBox(
                  height: 120,
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _sending ? null : _openConfirmSheet,
                    icon: AppTheme.sosIcon(size: 36, color: Colors.white),
                    label: Text(
                      l10n.sosEmergency,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.dangerRed,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radius),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                l10n.sosTapOnlyReal,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 20),
              Text(
                l10n.sosAlertHistory,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              if (history.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(l10n.sosNoAlerts),
                  ),
                )
              else
                for (final alert in history)
                  _HistoryRow(
                    alert: alert,
                    timeLabel: l10n.timeLabel(alert.triggeredAt),
                    statusColor: _statusColor(alert.status),
                  ),
              const SizedBox(height: 20),
              Text(
                l10n.emergencyNumbers,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    for (final (label, number) in <(String, String)>[
                      (l10n.emergencyRescue, '1122'),
                      (l10n.emergencyPolice, '15'),
                      (l10n.emergencyEdhi, '115'),
                    ]) ...[
                      ListTile(
                        leading:
                            const Icon(Icons.call, color: AppTheme.dangerRed),
                        title: Text(label,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(l10n.tapToCall),
                        trailing: Icon(AppTheme.forwardChevron(context)),
                        onTap: () => _callEmergency(number),
                      ),
                      if (number != '115') const Divider(indent: 56),
                    ],
                  ],
                ),
              ),
            ],
          )),
    );
  }
}

class _ActiveAlertCard extends StatelessWidget {
  const _ActiveAlertCard({
    required this.alert,
    required this.timeLabel,
    required this.elapsedLabel,
    required this.onCancel,
    required this.onResolve,
  });

  final SosAlert alert;
  final String timeLabel;
  final String elapsedLabel;
  final VoidCallback onCancel;
  final VoidCallback onResolve;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      color: AppTheme.dangerRed,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.warning_amber, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.sosActive,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  elapsedLabel,
                  style: const TextStyle(color: Colors.white),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${alert.reason.label} — ${alert.studentName}',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              alert.routeName == null
                  ? l10n.sosNoRouteTime(timeLabel)
                  : '${alert.routeName} • $timeLabel',
              style: const TextStyle(color: Colors.white),
            ),
            if (alert.note != null)
              Text(
                alert.note!,
                style: const TextStyle(color: Colors.white),
              ),
            Text(
              alert.locationLabel,
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onCancel,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white),
                    ),
                    child: Text(l10n.sosCancelAlert),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: onResolve,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppTheme.dangerRed,
                    ),
                    child: Text(l10n.sosResolve),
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

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.alert,
    required this.timeLabel,
    required this.statusColor,
  });

  final SosAlert alert;
  final String timeLabel;
  final Color statusColor;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: AppTheme.sosIcon(color: statusColor),
        title: Text(
          '${alert.reason.label} — ${alert.studentName}',
        ),
        subtitle: Text(
          alert.routeName == null
              ? '$timeLabel • ${alert.locationLabel}'
              : '${alert.routeName} • $timeLabel • ${alert.locationLabel}',
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppTheme.tagRadius),
          ),
          child: Text(
            alert.status.label,
            style: TextStyle(
              color: statusColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _SosConfirmSheet extends StatefulWidget {
  const _SosConfirmSheet({
    required this.routes,
    required this.sending,
    required this.onSend,
  });

  final List<BusRoute> routes;
  final bool sending;
  final Future<void> Function({
    required SosReason reason,
    String? routeId,
    String? routeName,
    required String studentName,
    String? note,
  }) onSend;

  @override
  State<_SosConfirmSheet> createState() => _SosConfirmSheetState();
}

class _SosConfirmSheetState extends State<_SosConfirmSheet> {
  SosReason _reason = SosReason.other;
  String? _routeId;
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  String? get _selectedRouteName {
    final id = _routeId;
    if (id == null) return null;
    for (final route in widget.routes) {
      if (route.id == id) return route.name;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.sosRaiseTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(l10n.sosRaiseBody),
            const SizedBox(height: 16),
            Text(
              l10n.sosWhatHappening,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final reason in SosReason.values)
                  ChoiceChip(
                    label: Text(reason.label),
                    selected: _reason == reason,
                    onSelected: (_) {
                      setState(() => _reason = reason);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String?>(
              initialValue: _routeId,
              decoration: InputDecoration(
                labelText: l10n.sosRouteOptional,
                border: const OutlineInputBorder(),
              ),
              items: <DropdownMenuItem<String?>>[
                DropdownMenuItem<String?>(
                  value: null,
                  child: Text(l10n.sosNoRouteSelected),
                ),
                for (final route in widget.routes)
                  DropdownMenuItem<String?>(
                    value: route.id,
                    child: Text(route.name),
                  ),
              ],
              onChanged: (value) {
                setState(() => _routeId = value);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: l10n.sosYourNameOptional,
                hintText: l10n.sosNameHint,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteController,
              decoration: InputDecoration(
                labelText: l10n.sosNoteOptional,
                hintText: l10n.sosNoteHint,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: widget.sending
                    ? null
                    : () async {
                        await widget.onSend(
                          reason: _reason,
                          routeId: _routeId,
                          routeName: _selectedRouteName,
                          studentName: _nameController.text,
                          note: _noteController.text,
                        );
                      },
                icon: AppTheme.sosIcon(),
                label: Text(l10n.sosSend),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.dangerRed,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
