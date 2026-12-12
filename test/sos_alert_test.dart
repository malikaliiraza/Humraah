import 'package:flutter_test/flutter_test.dart';
import 'package:saferide_campus/features/sos/models/sos_alert.dart';

void main() {
  SosAlert alertFor({
    String id = 'SOS-483920',
    String studentName = 'Ali Raza',
    String? routeId = 'route-a',
    String? routeName = 'Route A',
    SosReason reason = SosReason.medical,
    String? note,
    double? latitude = 31.5204,
    double? longitude = 74.3587,
    double? accuracy = 12,
    DateTime? triggeredAt,
    SosStatus status = SosStatus.active,
    DateTime? resolvedAt,
  }) {
    return SosAlert(
      id: id,
      studentName: studentName,
      routeId: routeId,
      routeName: routeName,
      reason: reason,
      note: note,
      latitude: latitude,
      longitude: longitude,
      accuracy: accuracy,
      triggeredAt: triggeredAt ?? DateTime(2026, 12, 6, 7, 42),
      status: status,
      resolvedAt: resolvedAt,
    );
  }

  test('defaults to the name Student and an active status', () {
    final alert = SosAlert(
      id: 'SOS-000001',
      reason: SosReason.accident,
      triggeredAt: DateTime(2026, 12, 6, 7, 42),
    );
    expect(alert.studentName, 'Student');
    expect(alert.status, SosStatus.active);
    expect(alert.routeId, isNull);
    expect(alert.routeName, isNull);
    expect(alert.latitude, isNull);
    expect(alert.resolvedAt, isNull);
  });

  test('JSON round-trip keeps every field', () {
    final alert = alertFor(note: 'Bus stopped near the main gate');
    final decoded = SosAlert.fromJson(alert.toJson());

    expect(decoded.id, 'SOS-483920');
    expect(decoded.studentName, 'Ali Raza');
    expect(decoded.routeId, 'route-a');
    expect(decoded.routeName, 'Route A');
    expect(decoded.reason, SosReason.medical);
    expect(decoded.note, 'Bus stopped near the main gate');
    expect(decoded.latitude, 31.5204);
    expect(decoded.longitude, 74.3587);
    expect(decoded.accuracy, 12);
    expect(decoded.triggeredAt, DateTime(2026, 12, 6, 7, 42));
    expect(decoded.status, SosStatus.active);
    expect(decoded.resolvedAt, isNull);
  });

  test('JSON round-trip keeps nulls for the optional fields', () {
    final alert = SosAlert(
      id: 'SOS-000002',
      reason: SosReason.other,
      triggeredAt: DateTime(2026, 12, 6, 8, 5),
    );
    final decoded = SosAlert.fromJson(alert.toJson());

    expect(decoded.studentName, 'Student');
    expect(decoded.routeId, isNull);
    expect(decoded.note, isNull);
    expect(decoded.latitude, isNull);
    expect(decoded.locationLabel, 'Location unavailable');
  });

  test('JSON round-trip keeps a resolved alert with its resolved time', () {
    final alert = alertFor(
      status: SosStatus.resolved,
      resolvedAt: DateTime(2026, 12, 6, 7, 55),
    );
    final decoded = SosAlert.fromJson(alert.toJson());

    expect(decoded.status, SosStatus.resolved);
    expect(decoded.resolvedAt, DateTime(2026, 12, 6, 7, 55));
  });

  test('fromJson throws on a missing reason or status, so the entry is skipped',
      () {
    expect(
      () => SosAlert.fromJson(<String, dynamic>{
        'id': 'SOS-000003',
        'triggeredAt': DateTime(2026, 12, 6, 7, 42).toIso8601String(),
        'status': 'active',
      }),
      throwsA(anything),
    );
    expect(
      () => SosAlert.fromJson(alertFor().toJson()..['reason'] = 'not-a-reason'),
      throwsA(anything),
    );
  });

  test('copyWith changes only the given fields', () {
    final alert = alertFor();
    final resolved = alert.copyWith(
      status: SosStatus.resolved,
      resolvedAt: DateTime(2026, 12, 6, 7, 55),
    );

    expect(resolved.status, SosStatus.resolved);
    expect(resolved.resolvedAt, DateTime(2026, 12, 6, 7, 55));
    expect(resolved.id, alert.id);
    expect(resolved.reason, SosReason.medical);
    expect(resolved.latitude, 31.5204);
    expect(alert.status, SosStatus.active);
    expect(alert.resolvedAt, isNull);
  });

  test('copyWith can cancel an alert', () {
    final cancelled = alertFor().copyWith(status: SosStatus.cancelled);
    expect(cancelled.status, SosStatus.cancelled);
    expect(cancelled.status.label, 'Cancelled');
  });

  test('every reason and status has an English label', () {
    expect(SosReason.accident.label, 'Accident');
    expect(SosReason.breakdown.label, 'Bus breakdown');
    expect(SosReason.medical.label, 'Medical');
    expect(SosReason.harassment.label, 'Harassment');
    expect(SosReason.other.label, 'Other');
    expect(SosStatus.active.label, 'Active');
    expect(SosStatus.resolved.label, 'Resolved');
    expect(SosStatus.cancelled.label, 'Cancelled');
  });

  test('locationLabel shows the position, or says it is unavailable', () {
    expect(
      alertFor().locationLabel,
      'Lat 31.5204, Lon 74.3587 (±12 m)',
    );
    expect(
      alertFor(latitude: 31.5, longitude: 74.3, accuracy: null).locationLabel,
      'Lat 31.5000, Lon 74.3000',
    );
    expect(
      alertFor(latitude: null, longitude: null, accuracy: null).locationLabel,
      'Location unavailable',
    );
  });
}
