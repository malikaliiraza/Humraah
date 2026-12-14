import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/firebase_config.dart';
import '../auth/auth_service.dart';
import '../auth/invite_service.dart';
import '../tickets/data/trip_ticket_repository.dart';
import 'trip.dart';

/// Trips and their assignments, persisted on device and synced to
/// Firestore best-effort (`trips/{tripId}`, `trip_assignments/{id}`)
/// when signed in. Sync state is honest on every record: local,
/// synced or syncFailed. Client-side code checks are demo-grade for
/// production; a sold deployment should redeem in a Cloud Function.
class TripRepository extends ChangeNotifier {
  TripRepository({SharedPreferences? prefs}) : _prefs = prefs;

  static const String tripsKey = 'humrah_trips_v1';
  static const String assignmentsKey = 'humrah_trip_assignments_v1';
  final SharedPreferences? _prefs;

  List<HumrahTrip> _trips = <HumrahTrip>[];
  List<TripAssignment> _assignments = <TripAssignment>[];
  bool _loaded = false;

  List<HumrahTrip> get trips => List.unmodifiable(_trips);
  List<TripAssignment> get assignments => List.unmodifiable(_assignments);

  Future<SharedPreferences> get _store async =>
      _prefs ?? await SharedPreferences.getInstance();

  bool get _online {
    if (!FirebaseConfig.isInitialised) return false;
    try {
      return FirebaseAuth.instance.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  Future<void> load() async {
    final prefs = await _store;
    _trips = _decode(prefs.getString(tripsKey), HumrahTrip.fromJson);
    _assignments =
        _decode(prefs.getString(assignmentsKey), TripAssignment.fromJson);
    _loaded = true;
    notifyListeners();
  }

  List<T> _decode<T>(String? raw, T Function(Map<String, dynamic>) fromJson) {
    if (raw == null) return <T>[];
    try {
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return <T>[];
    }
  }

  Future<void> _ensureLoaded() async {
    if (!_loaded) await load();
  }

  Future<void> _save() async {
    final prefs = await _store;
    await prefs.setString(
        tripsKey, jsonEncode(_trips.map((t) => t.toJson()).toList()));
    await prefs.setString(assignmentsKey,
        jsonEncode(_assignments.map((a) => a.toJson()).toList()));
    notifyListeners();
  }

  Future<bool> _sync(
      String collection, String id, Map<String, dynamic> data) async {
    if (!_online) return false;
    try {
      await FirebaseFirestore.instance
          .collection(collection)
          .doc(id)
          .set(data, SetOptions(merge: true))
          .timeout(const Duration(seconds: 8));
      return true;
    } catch (_) {
      return false;
    }
  }

  HumrahTrip? tripById(String? id) =>
      _trips.where((t) => t.tripId == id).firstOrNull;

  List<TripAssignment> assignmentsForTrip(String tripId) =>
      _assignments.where((a) => a.tripId == tripId).toList();

  /// Trips visible to [auth]: Admin sees every trip in the workspace;
  /// everyone else sees only the trip their code opened.
  List<HumrahTrip> visibleTrips(AuthService auth) {
    if (auth.role == UserRole.office) {
      return _trips
          .where((t) =>
              auth.workspaceId == null || t.universityId == auth.workspaceId)
          .toList();
    }
    final mine = tripById(auth.tripId);
    return mine == null ? <HumrahTrip>[] : [mine];
  }

  Future<HumrahTrip> createTrip({
    required AuthService auth,
    required String destination,
    required String purpose,
    required DateTime date,
    required String departureTime,
    required String returnTime,
    required String routeName,
    required String from,
    required String to,
    required List<String> stops,
    required String busNumber,
    String driverName = '',
  }) async {
    if (auth.role != UserRole.office) {
      throw StateError('Only Admin can create trips.');
    }
    await _ensureLoaded();
    var trip = HumrahTrip(
      tripId:
          'TRIP-${DateTime.now().microsecondsSinceEpoch.toRadixString(36).toUpperCase()}-${TripAssignment.newCode(UserRole.office).substring(4)}',
      universityId: auth.workspaceId ?? 'workspace',
      destination: destination.trim(),
      purpose: purpose.trim(),
      date: date,
      departureTime: departureTime.trim(),
      returnTime: returnTime.trim(),
      routeName: routeName.trim(),
      from: from.trim(),
      to: to.trim(),
      stops: stops,
      busNumber: busNumber.trim(),
      driverName: driverName.trim(),
      createdBy: auth.email ?? '',
    );
    final synced = await _sync('trips', trip.tripId, trip.toJson());
    trip = trip.copyWith(syncStatus: synced ? 'synced' : 'local');
    _trips = [trip, ..._trips];
    await _save();
    return trip;
  }

  Future<void> updateTrip(HumrahTrip trip) async {
    await _ensureLoaded();
    final synced = await _sync('trips', trip.tripId, trip.toJson());
    final next = trip.copyWith(syncStatus: synced ? 'synced' : trip.syncStatus);
    _trips = [for (final t in _trips) t.tripId == trip.tripId ? next : t];
    await _save();
  }

  String _uniqueCode(UserRole role) {
    final taken = <String>{
      for (final a in _assignments) TripAssignment.compact(a.code),
      for (final a in _assignments)
        if (a.parentCode != null) TripAssignment.compact(a.parentCode!),
    };
    var code = TripAssignment.newCode(role);
    while (taken.contains(TripAssignment.compact(code))) {
      code = TripAssignment.newCode(role);
    }
    return code;
  }

  /// Assigns one person to one trip and generates their own code.
  /// A student assignment also allots that student's ticket for this
  /// trip only and generates the separate parent code. Students can
  /// never assign themselves or create a ticket/code.
  Future<TripAssignment> assignPerson({
    required AuthService auth,
    required HumrahTrip trip,
    required String personName,
    required String identifier,
    required UserRole role,
    String email = '',
    String? childIdentifier,
    String? seat,
    bool paymentPaid = false,
    int paymentAmountPkr = 0,
  }) async {
    if (auth.role != UserRole.office) {
      throw StateError('Only Admin can assign people to a trip.');
    }
    await _ensureLoaded();
    String? ticketId;
    String? parentCode;
    if (role == UserRole.student) {
      final ticket = await const TripTicketRepository().allotTicket(
        auth: auth,
        studentName: personName.trim(),
        studentId: identifier.trim(),
        routeId: trip.tripId,
        routeName: trip.routeName,
        from: trip.from,
        to: trip.destination,
        tripAt: trip.date,
        seat: seat,
        paymentPaid: paymentPaid,
        paymentAmountPkr: paymentAmountPkr,
        tripId: trip.tripId,
        universityId: trip.universityId,
      );
      ticketId = ticket.ticketId;
      parentCode = ticket.stableParentLinkCode;
    }
    var assignment = TripAssignment(
      assignmentId:
          'ASG-${DateTime.now().microsecondsSinceEpoch.toRadixString(36).toUpperCase()}',
      tripId: trip.tripId,
      universityId: trip.universityId,
      personName: personName.trim(),
      identifier: identifier.trim(),
      email: email.trim(),
      role: role,
      code: _uniqueCode(role),
      ticketId: ticketId,
      parentCode: parentCode,
      childIdentifier: childIdentifier,
    );
    final synced = await _sync(
        'trip_assignments', assignment.assignmentId, assignment.toJson());
    assignment = assignment.copyWith(syncStatus: synced ? 'synced' : 'local');
    _assignments = [assignment, ..._assignments];
    if (role == UserRole.driver && trip.driverName != personName.trim()) {
      await updateTrip(trip.copyWith(driverName: personName.trim()));
    }
    await _save();
    return assignment;
  }

  Future<void> removeAssignment(String assignmentId) async {
    await _ensureLoaded();
    _assignments =
        _assignments.where((a) => a.assignmentId != assignmentId).toList();
    await _save();
  }

  Future<TripAssignment> regenerateCode(String assignmentId) async {
    await _ensureLoaded();
    TripAssignment? next;
    _assignments = [
      for (final a in _assignments)
        if (a.assignmentId == assignmentId)
          next = a.copyWith(
              code: _uniqueCode(a.role), revoked: false, clearRedeemed: true)
        else
          a,
    ];
    await _save();
    if (next != null) {
      await _sync('trip_assignments', next.assignmentId, next.toJson());
    }
    return next!;
  }

  Future<void> revokeCode(String assignmentId) async {
    await _ensureLoaded();
    _assignments = [
      for (final a in _assignments)
        a.assignmentId == assignmentId ? a.copyWith(revoked: true) : a,
    ];
    await _save();
  }

  static bool _identifierMatches(
      TripAssignment a, String entered, String? email) {
    final e = entered.trim().toLowerCase();
    if (e.isNotEmpty && e == a.identifier.trim().toLowerCase()) return true;
    if (e.isNotEmpty && e == a.email.trim().toLowerCase()) return true;
    final mail = (email ?? '').trim().toLowerCase();
    return mail.isNotEmpty &&
        (mail == a.identifier.trim().toLowerCase() ||
            mail == a.email.trim().toLowerCase());
  }

  /// Redeems a trip code (or a student's parent code). The same
  /// person may redeem again after sign-out with the same email; a
  /// different email cannot take over a redeemed code.
  Future<RedeemResult> redeemCode(String code, String identifier,
      {String? email}) async {
    await _ensureLoaded();
    final compact = TripAssignment.compact(code);
    if (compact.length < 8) {
      return const RedeemResult(error: RedeemError.badFormat);
    }
    // Parent code on a student assignment opens the parent portion
    // for that one child on that one trip.
    final student = _assignments
        .where((a) =>
            a.parentCode != null &&
            TripAssignment.compact(a.parentCode!) == compact)
        .firstOrNull;
    if (student != null) {
      if (student.revoked) {
        return const RedeemResult(error: RedeemError.revoked);
      }
      final trip = tripById(student.tripId);
      if (trip == null || !trip.isActive) {
        return const RedeemResult(error: RedeemError.expired);
      }
      return RedeemResult(
        role: UserRole.parent,
        identifier: student.identifier,
        workspaceId: student.universityId,
        tripId: student.tripId,
        childIdentifier: student.identifier,
      );
    }
    final assignment = _assignments
        .where((a) => TripAssignment.compact(a.code) == compact)
        .firstOrNull;
    if (assignment == null) {
      return const RedeemResult(error: RedeemError.notFound);
    }
    if (assignment.revoked) {
      return const RedeemResult(error: RedeemError.revoked);
    }
    final trip = tripById(assignment.tripId);
    if (trip == null || !trip.isActive) {
      return const RedeemResult(error: RedeemError.expired);
    }
    if (!_identifierMatches(assignment, identifier, email)) {
      return const RedeemResult(error: RedeemError.mismatch);
    }
    final redeemer = (email ?? identifier).trim().toLowerCase();
    if (assignment.redeemedBy != null &&
        assignment.redeemedBy!.toLowerCase() != redeemer) {
      return const RedeemResult(error: RedeemError.alreadyUsed);
    }
    final updated =
        assignment.copyWith(redeemedBy: redeemer, redeemedAt: DateTime.now());
    _assignments = [
      for (final a in _assignments)
        a.assignmentId == assignment.assignmentId ? updated : a,
    ];
    await _save();
    await _sync('trip_assignments', updated.assignmentId, updated.toJson());
    return RedeemResult(
      role: assignment.role,
      identifier: assignment.role == UserRole.parent
          ? (assignment.childIdentifier ?? assignment.identifier)
          : assignment.identifier,
      workspaceId: assignment.universityId,
      tripId: assignment.tripId,
      childIdentifier: assignment.role == UserRole.parent
          ? (assignment.childIdentifier ?? assignment.identifier)
          : null,
    );
  }
}
