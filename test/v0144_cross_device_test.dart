import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saferide_campus/core/app_localization.dart';
import 'package:saferide_campus/features/auth/auth_service.dart';
import 'package:saferide_campus/features/auth/invite_service.dart';
import 'package:saferide_campus/features/tripsystem/trip.dart';
import 'package:saferide_campus/features/tripsystem/trip_repository.dart';

/// v0.14.4 cross-device trip code redemption.
///
/// Firestore itself is not faked here: these tests cover the pure
/// pieces the remote path depends on (compact code fields, entry
/// normalization, merge behaviour, honest sync status) plus the
/// signed-out redemption verdict, which must stay notFound.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  TripAssignment student({
    String assignmentId = 'ASG-1',
    String code = 'STU-7K2P-9QX4',
    String? parentCode = 'PAR-3M8N-5R2T',
    bool revoked = false,
    String syncStatus = 'local',
  }) {
    return TripAssignment(
      assignmentId: assignmentId,
      tripId: 'TRIP-1',
      universityId: 'riphah-test',
      personName: 'Ali Raza',
      identifier: 'F24-BSSE-0068',
      email: 'ali@example.com',
      role: UserRole.student,
      code: code,
      ticketId: 'TKT-1',
      parentCode: parentCode,
      revoked: revoked,
      syncStatus: syncStatus,
    );
  }

  HumrahTrip trip({String tripId = 'TRIP-1', String destination = 'Lahore'}) {
    return HumrahTrip(
      tripId: tripId,
      universityId: 'riphah-test',
      destination: destination,
      purpose: 'Study tour',
      date: DateTime(2026, 12, 20),
      departureTime: '8:00 AM',
      returnTime: '6:00 PM',
      routeName: 'Sahiwal-Lahore',
      from: 'Main Campus',
      to: destination,
      stops: const ['Okara'],
      busNumber: 'BUS-1',
    );
  }

  group('compact code fields for Firestore lookup', () {
    test('toJson carries codeCompact and parentCodeCompact', () {
      final json = student().toJson();
      expect(json['code'], 'STU-7K2P-9QX4');
      expect(json['codeCompact'], 'STU7K2P9QX4');
      expect(json['parentCode'], 'PAR-3M8N-5R2T');
      expect(json['parentCodeCompact'], 'PAR3M8N5R2T');
    });

    test('parentCodeCompact is null when there is no parent code', () {
      const teacher = TripAssignment(
        assignmentId: 'ASG-2',
        tripId: 'TRIP-1',
        universityId: 'riphah-test',
        personName: 'Miss Sara',
        identifier: 'T-9',
        role: UserRole.teacher,
        code: 'TCH-AAAA-2222',
      );
      final json = teacher.toJson();
      expect(json['codeCompact'], 'TCHAAAA2222');
      expect(json['parentCode'], isNull);
      expect(json['parentCodeCompact'], isNull);
    });

    test('fromJson round-trip preserves code and parent code', () {
      final original = student(revoked: true, syncStatus: 'synced');
      final restored = TripAssignment.fromJson(original.toJson());
      expect(restored.assignmentId, original.assignmentId);
      expect(restored.tripId, original.tripId);
      expect(restored.code, 'STU-7K2P-9QX4');
      expect(restored.parentCode, 'PAR-3M8N-5R2T');
      expect(restored.identifier, 'F24-BSSE-0068');
      expect(restored.role, UserRole.student);
      expect(restored.revoked, isTrue);
      expect(restored.syncStatus, 'synced');
      // The compact fields survive a second serialization unchanged,
      // so a merged remote assignment re-syncs identically.
      expect(restored.toJson()['codeCompact'], 'STU7K2P9QX4');
      expect(restored.toJson()['parentCodeCompact'], 'PAR3M8N5R2T');
    });

    test('entered code normalizes to the stored compact form', () {
      final json = student().toJson();
      for (final entered in [
        'STU-7K2P-9QX4',
        'stu-7k2p-9qx4',
        'stu7k2p9qx4',
        'STU 7K2P 9QX4',
        ' stu - 7k2p - 9qx4 ',
      ]) {
        expect(TripAssignment.compact(entered), json['codeCompact'],
            reason: entered);
      }
      expect(TripAssignment.compact('par3m8n5r2t'), json['parentCodeCompact']);
    });

    test('canonicalCode rebuilds the dashed form for old documents', () {
      expect(TripRepository.canonicalCode('STU7K2P9QX4'), 'STU-7K2P-9QX4');
      expect(TripRepository.canonicalCode('PAR3M8N5R2T'), 'PAR-3M8N-5R2T');
      expect(TripRepository.canonicalCode('SHORT'), 'SHORT');
    });
  });

  group('merging a remotely fetched trip and assignment', () {
    test('mergeAssignment inserts a new assignment first', () {
      final existing = student(assignmentId: 'ASG-OLD', code: 'STU-AAAA-2222');
      final fetched = student(syncStatus: 'synced');
      final merged = TripRepository.mergeAssignment([existing], fetched);
      expect(merged, hasLength(2));
      expect(merged.first.assignmentId, 'ASG-1');
      expect(merged.last.assignmentId, 'ASG-OLD');
    });

    test('mergeAssignment replaces the same id instead of duplicating', () {
      final stale = student();
      final other = student(assignmentId: 'ASG-2', code: 'STU-BBBB-3333');
      final fetched = student(revoked: true, syncStatus: 'synced');
      final merged = TripRepository.mergeAssignment([stale, other], fetched);
      expect(merged, hasLength(2));
      expect(merged.first.revoked, isTrue);
      expect(merged.first.syncStatus, 'synced');
      expect(merged.last.assignmentId, 'ASG-2');
    });

    test('mergeTrip inserts a new trip and replaces a known one', () {
      final inserted =
          TripRepository.mergeTrip([trip(tripId: 'TRIP-0')], trip());
      expect(inserted.map((t) => t.tripId), ['TRIP-1', 'TRIP-0']);

      final replaced = TripRepository.mergeTrip(
        [trip(destination: 'Old'), trip(tripId: 'TRIP-2')],
        trip(destination: 'Lahore'),
      );
      expect(replaced, hasLength(2));
      expect(replaced.first.destination, 'Lahore');
      expect(replaced.last.tripId, 'TRIP-2');
    });
  });

  group('honest sync status', () {
    test('signed out is local, success is synced, failure is syncFailed', () {
      expect(TripRepository.syncStatusFor(online: false, succeeded: false),
          'local');
      expect(TripRepository.syncStatusFor(online: false, succeeded: true),
          'local');
      expect(TripRepository.syncStatusFor(online: true, succeeded: true),
          'synced');
      expect(TripRepository.syncStatusFor(online: true, succeeded: false),
          'syncFailed');
    });

    test('offline edit keeps previous status, online failure does not', () {
      expect(TripRepository.resolveSyncStatus('synced', 'local'), 'synced');
      expect(TripRepository.resolveSyncStatus('local', 'local'), 'local');
      expect(TripRepository.resolveSyncStatus('synced', 'syncFailed'),
          'syncFailed');
      expect(
          TripRepository.resolveSyncStatus('syncFailed', 'synced'), 'synced');
    });
  });

  group('redemption without a signed-in session', () {
    test('unknown well-formed code stays notFound, never offline', () async {
      final repo = TripRepository();
      await repo.load();
      final result = await repo.redeemCode('STU-7K2P-9QX4', 'F24-BSSE-0068');
      expect(result.ok, isFalse);
      expect(result.error, RedeemError.notFound);
    });

    test('short code is badFormat before any lookup', () async {
      final repo = TripRepository();
      await repo.load();
      final result = await repo.redeemCode('STU-12', 'F24-BSSE-0068');
      expect(result.error, RedeemError.badFormat);
    });
  });

  test('v0.14.5 version is consistent in app, pubspec and README', () {
    expect(const AppLocalizations(AppLanguage.english).versionLabel,
        'Version 0.14.5');
    expect(const AppLocalizations(AppLanguage.urdu).versionLabel,
        contains('0.14.5'));
    expect(File('pubspec.yaml').readAsStringSync(),
        contains('version: 0.14.5+29'));
    final readme = File('README.md').readAsStringSync();
    expect(readme, contains('**Version:** 0.14.5'));
    expect(readme, contains('Google sign-in on phones (v0.14.5)'));
    expect(readme, contains('Cross-device trip codes (v0.14.4)'));
    expect(readme, contains('match /trip_assignments/{assignmentId}'));
  });
}
