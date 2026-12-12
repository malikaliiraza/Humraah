import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/firebase_config.dart';

/// One bus currently sharing its live position through Firestore
/// (`live_buses/{routeId}`). Positions are only ever real GPS fixes
/// published by the driver/office device; nothing is simulated.
class LiveBus {
  const LiveBus({
    required this.routeId,
    required this.routeName,
    required this.driverName,
    required this.latitude,
    required this.longitude,
    required this.speedKmh,
    required this.updatedAt,
  });

  factory LiveBus.fromMap(String routeId, Map<String, dynamic> map) {
    final rawUpdated = map['updatedAt'];
    final updatedAt = rawUpdated is Timestamp
        ? rawUpdated.toDate()
        : DateTime.tryParse('${rawUpdated ?? ''}') ?? DateTime.now();
    return LiveBus(
      routeId: routeId,
      routeName: '${map['routeName'] ?? routeId}',
      driverName: '${map['driverName'] ?? ''}',
      latitude: (map['lat'] as num?)?.toDouble() ?? 0,
      longitude: (map['lng'] as num?)?.toDouble() ?? 0,
      speedKmh: (map['speedKmh'] as num?)?.toDouble() ?? 0,
      updatedAt: updatedAt,
    );
  }

  final String routeId;
  final String routeName;
  final String driverName;
  final double latitude;
  final double longitude;
  final double speedKmh;
  final DateTime updatedAt;

  /// A bus that has not reported for over two minutes is stale: shown
  /// marked, never presented as live.
  bool isStale(DateTime now) =>
      now.difference(updatedAt) > const Duration(minutes: 2);

  int ageSeconds(DateTime now) => now.difference(updatedAt).inSeconds;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'routeName': routeName,
        'driverName': driverName,
        'lat': latitude,
        'lng': longitude,
        'speedKmh': speedKmh,
        'updatedAt': FieldValue.serverTimestamp(),
      };
}

/// Reads and publishes live bus positions. Every method is a safe
/// no-op / empty stream when Firebase is unconfigured, so the Live
/// Track page still shows the phone's own GPS with an honest note.
class LiveBusService {
  const LiveBusService();

  bool get available => FirebaseConfig.isInitialised;

  CollectionReference<Map<String, dynamic>> get _collection =>
      FirebaseFirestore.instance.collection('live_buses');

  Stream<List<LiveBus>> watchLiveBuses() {
    if (!available) return const Stream<List<LiveBus>>.empty();
    return _collection.snapshots().map(
          (snapshot) => snapshot.docs
              .map((doc) => LiveBus.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  /// Publishes one fix. Callers throttle (the Live Track page writes at
  /// most once every five seconds).
  Future<void> publishFix({
    required String routeId,
    required String routeName,
    required String driverName,
    required double latitude,
    required double longitude,
    required double speedKmh,
  }) async {
    if (!available) return;
    try {
      await _collection.doc(routeId).set(
            LiveBus(
              routeId: routeId,
              routeName: routeName,
              driverName: driverName,
              latitude: latitude,
              longitude: longitude,
              speedKmh: speedKmh,
              updatedAt: DateTime.now(),
            ).toMap(),
          );
    } catch (_) {
      // Offline or rules not set yet: sharing retries on the next fix.
    }
  }

  Future<void> stopSharing(String routeId) async {
    if (!available) return;
    try {
      await _collection.doc(routeId).delete();
    } catch (_) {
      // The stale marker covers a bus that could not delete itself.
    }
  }
}
