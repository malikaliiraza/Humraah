import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_localization.dart';
import '../../../core/page_container.dart';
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

  void _showDetail(BuildContext context, BusRoute route) {
    final l10n = AppLocalizations.of(context);
    final repository = context.read<RouteRepository>();
    final prediction = repository.predictionFor(route);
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
              Text(route.name,
                  style: Theme.of(sheetContext).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                route.isCustom ? l10n.customRouteLabel : l10n.sampleRouteLabel,
                style: Theme.of(sheetContext).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              _DetailRow(label: l10n.fromLabel, value: route.from),
              _DetailRow(label: l10n.toLabel, value: route.to),
              _DetailRow(
                  label: l10n.departureTime, value: route.departureLabel),
              _DetailRow(label: l10n.expectedDelay, value: prediction.label),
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
    final routes = repository.routes.where((route) {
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
              repository.hasCustomRoutes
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
                      Text(l10n.noRoutesFound, textAlign: TextAlign.center),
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
