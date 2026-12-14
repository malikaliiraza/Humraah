import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_localization.dart';
import '../../core/app_theme.dart';
import '../../core/page_container.dart';
import '../auth/auth_service.dart';
import '../live/live_bus_service.dart';
import '../routes/data/models/bus_route.dart';
import '../routes/data/repositories/route_repository.dart';
import '../tracking/geo_math.dart';
import '../tracking/location_service.dart';
import 'map_view_model.dart';
import '../../core/back_button.dart';

/// Live Track page (v0.13.0): own GPS on OpenStreetMap with speed,
/// accuracy, last-updated and trail distance; share-my-location link;
/// real live buses from Firestore when the university account is
/// connected, and driver/office bus sharing. Bus positions are never
/// faked: without Firebase the page says so plainly.
class LiveMapScreen extends StatefulWidget {
  const LiveMapScreen({this.embedded = false, super.key});

  /// True inside the shell (no own app bar).
  final bool embedded;

  @override
  State<LiveMapScreen> createState() => _LiveMapScreenState();
}

typedef LiveTrackScreen = LiveMapScreen;

class _LiveMapScreenState extends State<LiveMapScreen> {
  static const double _initialZoom = 16;

  /// Sahiwal / Riphah area: where the map opens before any GPS fix, so
  /// the page is never empty when location is off.
  static const LatLng _defaultCentre = LatLng(30.66, 73.11);
  static const double _defaultZoom = 13;
  final LocationService _location = const LocationService();
  final LiveBusService _liveBuses = const LiveBusService();
  final MapViewModel _viewModel = MapViewModel();
  final MapController _mapController = MapController();
  final TextEditingController _driverName = TextEditingController();

  StreamSubscription<LiveLocation>? _subscription;
  LocationStatus? _status;
  bool _loading = true;
  bool _mapReady = false;
  double _zoom = _defaultZoom;
  LiveLocation? _lastFix;
  String? _sharingRouteId;
  String? _selectedRouteId;
  DateTime? _lastPublish;

  @override
  void initState() {
    super.initState();
    _begin();
  }

  Future<void> _begin() async {
    if (mounted) setState(() => _loading = true);
    final status = await _location.ensurePermission();
    if (!mounted) return;
    setState(() {
      _status = status;
      _loading = false;
    });
    if (status != LocationStatus.granted) return;
    final first = await _location.currentPosition();
    if (first != null && mounted) _onFix(first);
    await _subscription?.cancel();
    _subscription = _location.positionStream().listen(_onFix, onError: (_) {});
  }

  void _onFix(LiveLocation fix) {
    if (!mounted) return;
    setState(() => _lastFix = fix);
    final point = LatLng(fix.latitude, fix.longitude);
    _viewModel.applyFix(point);
    if (_viewModel.followMe && _mapReady) {
      if (_zoom == _defaultZoom) _zoom = _initialZoom;
      _mapController.move(point, _zoom);
    }
    _maybePublish(fix);
  }

  void _maybePublish(LiveLocation fix) {
    final routeId = _sharingRouteId;
    if (routeId == null || !_liveBuses.available) return;
    final now = DateTime.now();
    if (_lastPublish != null &&
        now.difference(_lastPublish!) < const Duration(seconds: 5)) {
      return;
    }
    _lastPublish = now;
    final route = _routeById(routeId);
    _liveBuses.publishFix(
      routeId: routeId,
      routeName: route?.name ?? routeId,
      driverName: _driverName.text.trim(),
      latitude: fix.latitude,
      longitude: fix.longitude,
      speedKmh: fix.speedKmh,
    );
  }

  BusRoute? _routeById(String id) {
    try {
      final routes = Provider.of<RouteRepository>(context, listen: false);
      for (final route in routes.routes) {
        if (route.id == id) return route;
      }
    } on ProviderNotFoundException {
      return null;
    }
    return null;
  }

  List<BusRoute> get _routes {
    try {
      return context.watch<RouteRepository>().routes;
    } on ProviderNotFoundException {
      return const [];
    }
  }

  UserRole? get _role {
    try {
      return context.watch<AuthService>().role;
    } on ProviderNotFoundException {
      return null;
    }
  }

  double get _trailMetres {
    final points = _viewModel.pathPoints;
    var total = 0.0;
    for (var i = 1; i < points.length; i++) {
      total += GeoMath.distanceMeters(
        GeoPoint(points[i - 1].latitude, points[i - 1].longitude),
        GeoPoint(points[i].latitude, points[i].longitude),
      );
    }
    return total;
  }

  Future<void> _shareMyLocation() async {
    final fix = _lastFix;
    if (fix == null) return;
    final l10n = AppLocalizations.of(context);
    final text = l10n.shareLocationText(fix.mapsLink);
    try {
      await SharePlus.instance.share(ShareParams(text: text));
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: fix.mapsLink));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.locationCopied)),
        );
      }
    }
  }

  void _zoomBy(double delta) {
    if (!_mapReady) return;
    _zoom = (_zoom + delta).clamp(3, 18);
    _mapController.move(_mapController.camera.center, _zoom);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _mapController.dispose();
    _viewModel.dispose();
    _driverName.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final body = ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        return SingleChildScrollView(
          child: PageContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.navLiveTrack,
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 12),
                if (_loading) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: 12),
                ],
                _buildMap(context),
                const SizedBox(height: 12),
                if (!_viewModel.hasPosition) ...[
                  _EmptyState(
                      status: _status, onTryAgain: _begin, loading: _loading),
                  const SizedBox(height: 12),
                ],
                _buildStats(context),
                const SizedBox(height: 12),
                _buildLiveBuses(context),
                const SizedBox(height: 12),
                _buildSharing(context),
              ],
            ),
          ),
        );
      },
    );
    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(
          leading: const HumrahBackButton(onDark: true),
          leadingWidth: 96,
          title: Text(l10n.liveMap)),
      body: body,
    );
  }

  Widget _buildMap(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final centre = _viewModel.centre ?? _defaultCentre;
    final trail = _viewModel.pathPoints;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 420,
        child: Stack(
          children: [
            StreamBuilder<List<LiveBus>>(
              stream: _liveBuses.watchLiveBuses(),
              builder: (context, snapshot) {
                final buses = snapshot.data ?? const <LiveBus>[];
                final now = DateTime.now();
                return FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: centre,
                    initialZoom:
                        _viewModel.hasPosition ? _initialZoom : _defaultZoom,
                    minZoom: 3,
                    maxZoom: 18,
                    onMapReady: () => _mapReady = true,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.malikaliiraza.saferide_campus',
                    ),
                    if (trail.length > 1)
                      PolylineLayer(polylines: [
                        Polyline(
                            points: trail,
                            color: AppTheme.primaryTeal,
                            strokeWidth: 4),
                      ]),
                    MarkerLayer(markers: [
                      for (final bus in buses)
                        Marker(
                          point: LatLng(bus.latitude, bus.longitude),
                          width: 120,
                          height: 56,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: bus.isStale(now)
                                      ? AppTheme.inkMuted
                                      : AppTheme.alertAmber,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(bus.routeName,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600)),
                              ),
                              Icon(Icons.directions_bus,
                                  color: bus.isStale(now)
                                      ? AppTheme.inkMuted
                                      : AppTheme.alertAmber,
                                  size: 28),
                            ],
                          ),
                        ),
                      if (_viewModel.hasPosition)
                        Marker(
                          point: centre,
                          width: 160,
                          height: 60,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryTeal,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(l10n.youOnTheBus,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600)),
                              ),
                              const Icon(Icons.directions_bus,
                                  color: AppTheme.primaryTeal, size: 32),
                            ],
                          ),
                        ),
                    ]),
                  ],
                );
              },
            ),
            PositionedDirectional(
              end: 12,
              top: 12,
              child: Column(children: [
                _MapButton(
                    icon: Icons.add,
                    tooltip: l10n.zoomIn,
                    onPressed: () => _zoomBy(1)),
                const SizedBox(height: 8),
                _MapButton(
                    icon: Icons.remove,
                    tooltip: l10n.zoomOut,
                    onPressed: () => _zoomBy(-1)),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStats(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final fix = _lastFix;
    final stats = <(String, String)>[
      (
        fix == null ? '—' : fix.speedKmh.toStringAsFixed(0),
        '${l10n.speed} (${l10n.kmh})'
      ),
      (
        fix?.accuracyMetres == null
            ? '—'
            : '${fix!.accuracyMetres!.round()} ${l10n.metres}',
        l10n.accuracy
      ),
      (GeoMath.formatDistance(_trailMetres), l10n.trailDistance),
      (fix == null ? '—' : l10n.timeLabel(fix.timestamp), l10n.lastUpdated),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(builder: (context, constraints) {
          final columns = constraints.maxWidth > 640 ? 4 : 2;
          return GridView.count(
            crossAxisCount: columns,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.65,
            children: [
              for (final (value, label) in stats)
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(value,
                            style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.primaryTeal)),
                        Text(label,
                            style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ),
                ),
            ],
          );
        }),
        const SizedBox(height: 12),
        Wrap(spacing: 12, runSpacing: 8, children: [
          OutlinedButton.icon(
            onPressed: () {
              final centre = _viewModel.centre;
              if (centre != null && _mapReady) {
                _mapController.move(centre, _zoom);
              }
            },
            icon: const Icon(Icons.my_location),
            label: Text(l10n.centreOnMe),
          ),
          OutlinedButton.icon(
            onPressed: _lastFix == null ? null : _shareMyLocation,
            icon: const Icon(Icons.share_location),
            label: Text(l10n.shareMyLocation),
          ),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text(l10n.followMe),
            Switch(
                value: _viewModel.followMe, onChanged: _viewModel.setFollowMe),
          ]),
        ]),
        if (_lastFix == null) ...[
          const SizedBox(height: 8),
          Text(l10n.shareNeedsLocation,
              style: Theme.of(context).textTheme.bodySmall),
        ],
        const SizedBox(height: 8),
        Text(l10n.mapScopeNote, style: Theme.of(context).textTheme.bodySmall),
        Text(
          _viewModel.pathPoints.isEmpty
              ? l10n.waitingFirstFix
              : l10n.gpsFixesTrail(_viewModel.pathPoints.length),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _buildLiveBuses(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.liveBuses,
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (!_liveBuses.available)
              Text(l10n.busSharingNote)
            else
              StreamBuilder<List<LiveBus>>(
                stream: _liveBuses.watchLiveBuses(),
                builder: (context, snapshot) {
                  final buses = snapshot.data ?? const <LiveBus>[];
                  if (buses.isEmpty) return Text(l10n.noLiveBuses);
                  final now = DateTime.now();
                  return Column(
                    children: [
                      for (final bus in buses)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.directions_bus,
                              color: bus.isStale(now)
                                  ? AppTheme.inkMuted
                                  : AppTheme.onTimeGreen),
                          title: Text(bus.driverName.isEmpty
                              ? bus.routeName
                              : '${bus.routeName} • ${bus.driverName}'),
                          subtitle: Text(bus.isStale(now)
                              ? l10n.staleBus((bus.ageSeconds(now) / 60).ceil())
                              : '${l10n.liveBusFresh(bus.ageSeconds(now))} • ${bus.speedKmh.toStringAsFixed(0)} ${l10n.kmh}'),
                        ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSharing(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final role = _role;
    if (role != UserRole.driver && role != UserRole.office) {
      return const SizedBox.shrink();
    }
    final routes = _routes;
    final sharing = _sharingRouteId != null;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.shareLiveLocation,
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (!_liveBuses.available) Text(l10n.busSharingNote),
            if (!context.watch<AuthService>().isSignedIn) ...[
              Text(l10n.sharingNeedsSignIn),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => context.read<AuthService>().signOut(),
                icon: const Icon(Icons.login),
                label: Text(l10n.signInToShare),
              ),
            ] else ...[
              const SizedBox(height: 12),
              TextField(
                controller: _driverName,
                decoration: InputDecoration(
                  labelText: l10n.driverNameLabel,
                  border: const OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              if (sharing)
                Text(
                  _lastPublish == null
                      ? l10n.sharingWaitingGps
                      : '${l10n.sharingBusFor(_routeById(_sharingRouteId!)?.name ?? _sharingRouteId!)} • ${l10n.lastSentAt(l10n.timeLabel(_lastPublish!))}',
                  style: const TextStyle(
                      color: AppTheme.onTimeGreen, fontWeight: FontWeight.w600),
                )
              else
                DropdownButtonFormField<String>(
                  decoration: InputDecoration(
                    labelText: l10n.chooseRouteToShare,
                    border: const OutlineInputBorder(),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                  items: [
                    for (final route in routes)
                      DropdownMenuItem(
                          value: route.id, child: Text(route.name)),
                  ],
                  onChanged: (value) =>
                      setState(() => _selectedRouteId = value),
                ),
              const SizedBox(height: 12),
              if (sharing)
                OutlinedButton.icon(
                  onPressed: () async {
                    final routeId = _sharingRouteId!;
                    setState(() => _sharingRouteId = null);
                    await _liveBuses.stopSharing(routeId);
                  },
                  icon: const Icon(Icons.stop_circle_outlined),
                  label: Text(l10n.stopSharingBus),
                )
              else
                ElevatedButton.icon(
                  onPressed: _selectedRouteId == null
                      ? null
                      : () {
                          setState(() => _sharingRouteId = _selectedRouteId);
                          final fix = _lastFix;
                          if (fix != null) {
                            _lastPublish = null;
                            _maybePublish(fix);
                          }
                        },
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

class _EmptyState extends StatelessWidget {
  const _EmptyState(
      {required this.status, required this.onTryAgain, this.loading = false});

  final LocationStatus? status;
  final VoidCallback onTryAgain;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final detail = switch (status) {
      LocationStatus.denied ||
      LocationStatus.deniedForever =>
        l10n.locationPermissionOff,
      LocationStatus.serviceDisabled => l10n.locationServicesOff,
      _ => l10n.noGpsFixYet,
    };
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(Icons.location_off,
                size: 40,
                color: Theme.of(context).colorScheme.onSurfaceVariant),
            const SizedBox(height: 16),
            Text(l10n.locationUnavailableTitle,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(detail, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: loading ? null : onTryAgain,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryTeal,
                foregroundColor: Colors.white,
                minimumSize: const Size(180, 52),
              ),
              icon: loading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.refresh, color: Colors.white),
              label: Text(l10n.tryAgain,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 24),
            Text(l10n.mapScopeNote, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton(
      {required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 2,
      child:
          IconButton(icon: Icon(icon), tooltip: tooltip, onPressed: onPressed),
    );
  }
}
