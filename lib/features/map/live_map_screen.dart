import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/app_localization.dart';
import '../../core/app_theme.dart';
import '../tracking/location_service.dart';
import 'map_view_model.dart';

/// Live map tracking (v0.7.0): the phone's own GPS position on an
/// OpenStreetMap map, with the trail of real fixes collected while this
/// screen is open.
///
/// Honest scope: this map shows *this phone's* GPS because the phone is
/// on the bus. There is no backend tracking other buses — sharing the
/// bus location with parents is still on the roadmap, and the screen
/// says so. Recorded trips store no coordinates, so the path is the
/// live trail of this session's real fixes; it starts empty and is never
/// seeded. When there is no GPS fix the map does not render at all — the
/// screen shows the empty state instead.
class LiveMapScreen extends StatefulWidget {
  const LiveMapScreen({super.key});

  @override
  State<LiveMapScreen> createState() => _LiveMapScreenState();
}

class _LiveMapScreenState extends State<LiveMapScreen> {
  static const double _initialZoom = 16;
  static const double _minZoom = 3;
  static const double _maxZoom = 18;

  final LocationService _location = const LocationService();
  final MapViewModel _viewModel = MapViewModel();
  final MapController _mapController = MapController();

  StreamSubscription<LiveLocation>? _subscription;
  LocationStatus? _status;
  bool _loading = true;
  bool _mapReady = false;
  double _zoom = _initialZoom;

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
    _subscription = _location.positionStream().listen(
          _onFix,
          onError: (_) {},
        );
  }

  void _onFix(LiveLocation fix) {
    if (!mounted) return;
    final point = LatLng(fix.latitude, fix.longitude);
    _viewModel.applyFix(point);
    if (_viewModel.followMe && _mapReady) {
      _mapController.move(point, _zoom);
    }
  }

  void _zoomBy(double delta) {
    if (!_mapReady) return;
    _zoom = (_zoom + delta).clamp(_minZoom, _maxZoom);
    _mapController.move(_mapController.camera.center, _zoom);
  }

  void _centreOnMe() {
    final centre = _viewModel.centre;
    if (centre != null) _mapController.move(centre, _zoom);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _mapController.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context).liveMap)),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) {
          if (_loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!_viewModel.hasPosition) {
            return _EmptyState(
              status: _status,
              onTryAgain: _begin,
            );
          }
          return _MapBody(
            viewModel: _viewModel,
            mapController: _mapController,
            onMapReady: () => _mapReady = true,
            onZoomIn: () => _zoomBy(1),
            onZoomOut: () => _zoomBy(-1),
            onCentreOnMe: _centreOnMe,
          );
        },
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.status, required this.onTryAgain});

  final LocationStatus? status;
  final VoidCallback onTryAgain;

  String _detail(AppLocalizations l10n) {
    return switch (status) {
      LocationStatus.denied ||
      LocationStatus.deniedForever =>
        l10n.locationPermissionOff,
      LocationStatus.serviceDisabled => l10n.locationServicesOff,
      _ => l10n.noGpsFixYet,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.all(AppTheme.spacing),
      children: [
        const SizedBox(height: 48),
        Icon(Icons.location_off,
            size: 40, color: Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(height: 16),
        Text(
          l10n.locationUnavailableTitle,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Text(
          _detail(l10n),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        ElevatedButton.icon(
          onPressed: onTryAgain,
          icon: const Icon(Icons.refresh),
          label: Text(l10n.tryAgain),
        ),
        const SizedBox(height: 24),
        Text(
          l10n.mapScopeNote,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _MapBody extends StatelessWidget {
  const _MapBody({
    required this.viewModel,
    required this.mapController,
    required this.onMapReady,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onCentreOnMe,
  });

  final MapViewModel viewModel;
  final MapController mapController;
  final VoidCallback onMapReady;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onCentreOnMe;

  @override
  Widget build(BuildContext context) {
    final centre = viewModel.centre!;
    final trail = viewModel.pathPoints;
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              FlutterMap(
                mapController: mapController,
                options: MapOptions(
                  initialCenter: centre,
                  initialZoom: 16,
                  minZoom: 3,
                  maxZoom: 18,
                  onMapReady: onMapReady,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.malikaliiraza.saferide_campus',
                  ),
                  if (trail.length > 1)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: trail,
                          color: AppTheme.primaryTeal,
                          strokeWidth: 4,
                        ),
                      ],
                    ),
                  MarkerLayer(
                    markers: [
                      for (final point in trail)
                        Marker(
                          point: point,
                          width: 10,
                          height: 10,
                          child: Container(
                            decoration: const BoxDecoration(
                              color: AppTheme.primaryTeal,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      Marker(
                        point: centre,
                        width: 180,
                        height: 64,
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryTeal,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                l10n.youOnTheBus,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.directions_bus,
                              color: AppTheme.primaryTeal,
                              size: 32,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Positioned(
                right: 12,
                top: 12,
                child: Column(
                  children: [
                    _MapControlButton(
                      icon: Icons.add,
                      tooltip: l10n.zoomIn,
                      onPressed: onZoomIn,
                    ),
                    const SizedBox(height: 8),
                    _MapControlButton(
                      icon: Icons.remove,
                      tooltip: l10n.zoomOut,
                      onPressed: onZoomOut,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Container(
          color: Theme.of(context).cardColor,
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spacing,
            vertical: 8,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onCentreOnMe,
                      icon: const Icon(Icons.my_location),
                      label: Text(l10n.centreOnMe),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(l10n.followMe),
                  Switch(
                    value: viewModel.followMe,
                    onChanged: viewModel.setFollowMe,
                  ),
                ],
              ),
              Text(
                l10n.mapScopeNote,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                trail.isEmpty
                    ? l10n.waitingFirstFix
                    : l10n.gpsFixesTrail(trail.length),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MapControlButton extends StatelessWidget {
  const _MapControlButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).cardColor,
      shape: const CircleBorder(),
      elevation: 2,
      child: IconButton(
        icon: Icon(icon),
        tooltip: tooltip,
        onPressed: onPressed,
      ),
    );
  }
}
