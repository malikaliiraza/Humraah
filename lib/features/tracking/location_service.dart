import 'package:geolocator/geolocator.dart';

/// Live GPS location, wrapped so the app degrades gracefully when
/// permission is denied or the device has no fix (web without permission,
/// emulator without a location set, ...).
///
/// The screen that uses this works in manual mode without GPS — the trip
/// is still recorded, just without a location trail.
enum LocationStatus {
  granted,
  denied,
  deniedForever,
  serviceDisabled,
  unavailable,
}

class LiveLocation {
  const LiveLocation({
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    this.speedMps,
    this.accuracyMetres,
    this.headingDegrees,
  });

  factory LiveLocation.fromPosition(Position position) {
    return LiveLocation(
      latitude: position.latitude,
      longitude: position.longitude,
      timestamp: position.timestamp,
      speedMps: position.speed,
      accuracyMetres: position.accuracy,
      headingDegrees: position.heading,
    );
  }

  final double latitude;
  final double longitude;
  final DateTime timestamp;

  /// Speed in metres per second, as reported by the device (may be 0).
  final double? speedMps;

  /// Horizontal accuracy in metres, when the device reports it.
  final double? accuracyMetres;

  /// Heading in degrees from north, when the device reports it.
  final double? headingDegrees;

  double get speedKmh => (speedMps ?? 0) * 3.6;

  /// A Google Maps link for this exact position, for sharing.
  String get mapsLink => 'https://www.google.com/maps?q=$latitude,$longitude';
}

class LocationService {
  const LocationService();

  Future<LocationStatus> ensurePermission() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return LocationStatus.serviceDisabled;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        return LocationStatus.denied;
      }
      if (permission == LocationPermission.deniedForever) {
        return LocationStatus.deniedForever;
      }
      return LocationStatus.granted;
    } catch (_) {
      return LocationStatus.unavailable;
    }
  }

  /// Permission/service state without asking the user for anything:
  /// used by the home screen's "Live map" card so it can show whether
  /// GPS is available before the student opens the map. Unlike
  /// [ensurePermission] this never requests permission.
  Future<LocationStatus> checkStatus() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return LocationStatus.serviceDisabled;
      }
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        return LocationStatus.denied;
      }
      if (permission == LocationPermission.deniedForever) {
        return LocationStatus.deniedForever;
      }
      return LocationStatus.granted;
    } catch (_) {
      return LocationStatus.unavailable;
    }
  }

  /// Returns the current position, or null when permission is denied, the
  /// service is off, or there is no fix. The call never hangs waiting for
  /// a fix: after 10 seconds it gives up and returns null, so an SOS
  /// alert raised without GPS still goes out, without a position.
  Future<LiveLocation?> currentPosition() async {
    try {
      final position = await Geolocator.getCurrentPosition().timeout(
        const Duration(seconds: 10),
      );
      return LiveLocation.fromPosition(position);
    } catch (_) {
      return null;
    }
  }

  Stream<LiveLocation> positionStream() {
    const settings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 5,
    );
    return Geolocator.getPositionStream(
      locationSettings: settings,
    ).map(LiveLocation.fromPosition);
  }
}
