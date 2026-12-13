import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_localization.dart';
import '../../../core/app_theme.dart';
import '../../../core/data_scope.dart';
import '../../../core/page_container.dart';
import '../../auth/auth_service.dart';
import '../../live/live_bus_service.dart';
import '../../pass/data/bus_pass_repository.dart';
import '../../tickets/data/trip_ticket_repository.dart';
import '../../admin/data/admin_repository.dart';
import '../domain/delay_predictor.dart';
import '../data/models/bus_route.dart';
import '../data/repositories/route_repository.dart';
import 'route_card.dart';

enum _RouteFilter { all, sample, custom }

/// Routes page: search, filter, timetable-style list, and a detail
/// sheet per route with ticket and start-trip actions.
class RoutesScreen extends StatefulWidget {
  const RoutesScreen({super.key});

  @override
  State<RoutesScreen> createState() => _RoutesScreenState();
}

class _RoutesScreenState extends State<RoutesScreen> {
  String _query = '';
  _RouteFilter _filter = _RouteFilter.all;
  Set<String> _ownRouteIds = <String>{};

  @override
  void initState() {
    super.initState();
    _loadOwnRoutes();
  }

  Future<void> _loadOwnRoutes() async {
    final auth = context.read<AuthService>();
    if (auth.isDemo) await const TripTicketRepository().ensureDemoTicket();
    final tickets = await const TripTicketRepository().visibleTickets(auth);
    final pass = await const BusPassRepository().loadPass();
    if (!mounted) return;
    setState(() {
      _ownRouteIds = {
        for (final ticket in tickets) ticket.routeId,
        if (pass != null && pass.isOfficeIssued) pass.routeId,
      };
    });
  }

  void _showDetail(BuildContext context, BusRoute route) {
    final l10n = AppLocalizations.of(context);
    final repository = context.read<RouteRepository>();
    final prediction = repository.predictionFor(route);
    final relevant = delayBadgeRelevant(route, DateTime.now());
    final admin = context.read<AdminRepository>();
    final buses = admin.buses.where((bus) => bus.routeId == route.id).toList();
    final busIds = buses.map((bus) => bus.id).toSet();
    final drivers = admin.drivers
        .where((driver) => busIds.contains(driver.assignedBusId))
        .toList();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(route.name,
                        style: Theme.of(sheetContext).textTheme.titleLarge),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: l10n.close,
                    onPressed: () => Navigator.of(sheetContext).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                route.isCustom ? l10n.customRouteLabel : l10n.sampleRouteLabel,
                style: Theme.of(sheetContext).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              Text(l10n.stopsLabel,
                  style: Theme.of(sheetContext).textTheme.titleSmall),
              const SizedBox(height: 8),
              _StopRow(label: route.from, isFirst: true),
              _StopRow(label: route.to, isFirst: false),
              const SizedBox(height: 8),
              StreamBuilder<List<LiveBus>>(
                stream: const LiveBusService().watchLiveBuses(),
                builder: (context, snapshot) {
                  final bus = (snapshot.data ?? const <LiveBus>[])
                      .where((b) => b.routeId == route.id)
                      .firstOrNull;
                  if (bus == null || bus.isStale(DateTime.now())) {
                    return _DetailRow(
                      label: l10n.nextStop,
                      value: l10n.etaUnavailable,
                    );
                  }
                  // Honest ETA estimate from reported speed; without a
                  // usable speed we say unavailable instead of inventing.
                  final eta = bus.speedKmh > 5
                      ? l10n.etaMinutes((30 / bus.speedKmh * 60).ceil())
                      : l10n.etaUnavailable;
                  return Column(
                    children: [
                      _DetailRow(
                        label: l10n.nextStop,
                        value: route.to,
                      ),
                      _DetailRow(label: 'ETA', value: eta),
                    ],
                  );
                },
              ),
              _DetailRow(
                  label: l10n.departureTime, value: route.departureLabel),
              _DetailRow(
                label: l10n.expectedDelay,
                value: relevant
                    ? prediction.label
                    : l10n.scheduledAt(route.departureLabel),
              ),
              _DetailRow(
                label: l10n.driverAndBus,
                value: drivers.isEmpty && buses.isEmpty
                    ? l10n.driverAssignedByOffice
                    : [
                        for (final driver in drivers) driver.name,
                        for (final bus in buses) bus.plateNumber,
                      ].join(' • '),
              ),
              if (repository.usesRecordedHistory(route.id))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(l10n.predictionFromRecorded,
                      style: Theme.of(sheetContext).textTheme.bodySmall),
                ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        openRouteTicket(context, route);
                      },
                      icon: const Icon(Icons.qr_code_2),
                      label: Text(l10n.showMyTicket),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        startRouteTrip(context, route);
                      },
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repository = context.watch<RouteRepository>();
    final query = _query.trim().toLowerCase();
    final auth = context.watch<AuthService>();
    final scoped = DataScope.isScoped(auth);
    final visible =
        DataScope.visibleRoutes(auth, repository.routes, _ownRouteIds);
    final routes = visible.where((route) {
      final matchesFilter = switch (_filter) {
        _RouteFilter.all => true,
        _RouteFilter.sample => !route.isCustom,
        _RouteFilter.custom => route.isCustom,
      };
      final matchesQuery = query.isEmpty ||
          route.name.toLowerCase().contains(query) ||
          route.from.toLowerCase().contains(query) ||
          route.to.toLowerCase().contains(query);
      return matchesFilter && matchesQuery;
    }).toList()
      ..sort((a, b) => a.departureMinutes.compareTo(b.departureMinutes));

    return SingleChildScrollView(
      child: PageContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.todaysRoutes,
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text(
              scoped
                  ? l10n.myRouteOnly
                  : repository.hasCustomRoutes
                      ? l10n.routesWithCustomNote
                      : l10n.sampleRoutesNote,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            TextField(
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: l10n.searchRoutes,
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            if (!scoped)
              SegmentedButton<_RouteFilter>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                      value: _RouteFilter.all, label: Text(l10n.allRoutes)),
                  ButtonSegment(
                      value: _RouteFilter.sample, label: Text(l10n.sampleOnly)),
                  ButtonSegment(
                      value: _RouteFilter.custom,
                      label: Text(l10n.yourRoutesOnly)),
                ],
                selected: {_filter},
                onSelectionChanged: (s) => setState(() => _filter = s.first),
              ),
            const SizedBox(height: 16),
            if (routes.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Icon(Icons.route, size: 36),
                      const SizedBox(height: 12),
                      Text(
                        scoped ? l10n.noAllottedRoute : l10n.noRoutesFound,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            else
              for (final route in routes)
                RouteCard(
                  route: route,
                  prediction: repository.predictionFor(route),
                  usesRecordedHistory: repository.usesRecordedHistory(route.id),
                  onTap: () => _showDetail(context, route),
                ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _StopRow extends StatelessWidget {
  const _StopRow({required this.label, required this.isFirst});

  final String label;
  final bool isFirst;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: isFirst ? AppTheme.primaryTeal : AppTheme.amberBright,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(label)),
        ],
      ),
    );
  }
}
