import 'package:flutter/material.dart';

import '../../../core/app_localization.dart';
import '../../../core/app_theme.dart';
import '../../tickets/data/models/campus_ticket.dart';
import '../../tickets/data/ticket_repository.dart';
import '../../tickets/presentation/qr_ticket_screen.dart';
import '../../tracking/presentation/trip_tracking_screen.dart';
import '../data/models/bus_route.dart';
import '../domain/delay_predictor.dart';

/// Opens the QR ticket for [route], issuing and storing it first so a
/// conductor scan on this phone can validate it.
Future<void> openRouteTicket(BuildContext context, BusRoute route) async {
  final l10n = AppLocalizations.of(context);
  const tickets = TicketRepository();
  final serial = await tickets.nextSerial();
  final ticket = CampusTicket.sample(
    routeName: route.name,
    from: route.from,
    to: route.to,
    dateLabel: l10n.dateWithWeekday(DateTime.now()),
    seat: '12A',
    serial: serial,
  );
  await tickets.issueTicket(
    IssuedTicket(
      code: ticket.code,
      routeName: ticket.routeName,
      from: ticket.from,
      to: ticket.to,
      dateLabel: ticket.dateLabel,
      seat: ticket.seat,
    ),
  );
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => QrTicketScreen(ticket: ticket)),
  );
}

Future<void> startRouteTrip(BuildContext context, BusRoute route) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => TripTrackingScreen(route: route),
    ),
  );
}

/// Colour for a delay prediction: green on time, amber watch, red late.
/// Semantic only, never decoration.
Color delayColor(DelayPrediction prediction) {
  if (prediction.isDelayed) return AppTheme.dangerRed;
  if (!prediction.isOnTime) return AppTheme.alertAmber;
  return AppTheme.onTimeGreen;
}

/// One route as a timetable row: name, from-to, departure, delay badge,
/// and ticket / start-trip actions. The route line with its two stops
/// is Humrah's signature detail.
class RouteCard extends StatelessWidget {
  const RouteCard({
    required this.route,
    required this.prediction,
    required this.usesRecordedHistory,
    this.onTap,
    this.now,
    super.key,
  });

  final BusRoute route;
  final DelayPrediction prediction;
  final bool usesRecordedHistory;
  final VoidCallback? onTap;

  /// Clock override for tests; defaults to the real time. The delay
  /// badge only shows near the departure (see [delayBadgeRelevant]).
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final relevant = delayBadgeRelevant(route, now ?? DateTime.now());
    final color = relevant ? delayColor(prediction) : AppTheme.inkMuted;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radius),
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
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppTheme.tagRadius),
                      border: Border.all(color: color.withValues(alpha: 0.45)),
                    ),
                    child: Text(
                      relevant
                          ? prediction.label
                          : l10n.scheduledAt(route.departureLabel),
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _RouteLine(from: route.from, to: route.to),
              const SizedBox(height: 8),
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
                      onPressed: () => openRouteTicket(context, route),
                      icon: const Icon(Icons.qr_code_2),
                      label: Text(l10n.showMyTicket),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => startRouteTrip(context, route),
                      icon: const Icon(Icons.navigation),
                      label: Text(l10n.startTrip),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The signature route line: a teal line with a stop dot at each end
/// and the amber bus point between them.
class _RouteLine extends StatelessWidget {
  const _RouteLine({required this.from, required this.to});

  final String from;
  final String to;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Row(
      children: [
        const _StopDot(color: AppTheme.primaryTeal),
        const SizedBox(width: 8),
        Expanded(child: Text(from, overflow: TextOverflow.ellipsis)),
        const SizedBox(width: 8),
        Expanded(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(height: 2, color: AppTheme.primaryTeal),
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
        ),
        const SizedBox(width: 8),
        Icon(
          rtl ? Icons.arrow_back : Icons.arrow_forward,
          size: 16,
          color: AppTheme.primaryTeal,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            to,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        const _StopDot(color: AppTheme.amberBright),
      ],
    );
  }
}

class _StopDot extends StatelessWidget {
  const _StopDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 1.5),
      ),
    );
  }
}
