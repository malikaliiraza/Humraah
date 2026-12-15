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

  /// Honest sync status for one Firestore write: not signed in is
  /// 'local' (never left this device), a completed write is
  /// 'synced', and signed in but the write failed or timed out is
  /// 'syncFailed' — never silently reported as local or synced.
  static String syncStatusFor(
          {required bool online, required bool succeeded}) =>
      !online ? 'local' : (succeeded ? 'synced' : 'syncFailed');

  /// Status after editing an existing record: an offline edit keeps
  /// the previous status (a synced record is not downgraded just
  /// because this edit could not be checked), while an online
  /// failure is honestly 'syncFailed'.
  static String resolveSyncStatus(String previous, String attempt) =>
      attempt == 'local' ? previous : attempt;

  /// Replaces the trip with the same id, or inserts it first.
  static List<HumrahTrip> mergeTrip(List<HumrahTrip> trips, HumrahTrip trip) {
    if (trips.any((t) => t.tripId == trip.tripId)) {
      return [for (final t in trips) t.tripId == trip.tripId ? trip : t];
    }
    return [trip, ...trips];
  }

  /// Replaces the assignment with the same id, or inserts it first.
  static List<TripAssignment> mergeAssignment(
      List<TripAssignment> assignments, TripAssignment assignment) {
    if (assignments.any((a) => a.assignmentId == assignment.assignmentId)) {
      return [
        for (final a in assignments)
          a.assignmentId == assignment.assignmentId ? assignment : a,
      ];
    }
    return [assignment, ...assignments];
  }

  /// Writes one document to Firestore, returning the honest sync
  /// status ('local' | 'synced' | 'syncFailed').
  Future<String> _sync(
      String collection, String id, Map<String, dynamic> data) async {
    if (!_online) return 'local';
    try {
      await FirebaseFirestore.instance
          .collection(collection)
          .doc(id)
          .set(data, SetOptions(merge: true))
          .timeout(const Duration(seconds: 8));
      return 'synced';
    } catch (_) {
      return 'syncFailed';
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
    final status = await _sync('trips', trip.tripId, trip.toJson());
    trip = trip.copyWith(syncStatus: status);
    _trips = [trip, ..._trips];
    await _save();
    return trip;
  }

  Future<void> updateTrip(HumrahTrip trip) async {
    await _ensureLoaded();
    final status = await _sync('trips', trip.tripId, trip.toJson());
    final next =
        trip.copyWith(syncStatus: resolveSyncStatus(trip.syncStatus, status));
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
    final status = await _sync(
        'trip_assignments', assignment.assignmentId, assignment.toJson());
    assignment = assignment.copyWith(syncStatus: status);
    _assignments = [assignment, ..._assignments];
    if (role == UserRole.driver && trip.driverName != personName.trim()) {
      await updateTrip(trip.copyWith(driverName: personName.trim()));
    }
    await _save();
    return assignment;
  }

  Future<void> removeAssignment(String assignmentId) async {
    await _ensureLoaded();
    final removed =
        _assignments.where((a) => a.assignmentId == assignmentId).firstOrNull;
    _assignments =
        _assignments.where((a) => a.assignmentId != assignmentId).toList();
    await _save();
    if (removed != null) {
      // Tombstone, not delete: other devices must stop redeeming
      // this code, and a merge keeps the compact code fields so the
      // remote lookup still finds it and reports it revoked.
      await _sync('trip_assignments', assignmentId, <String, dynamic>{
        ...removed.copyWith(revoked: true).toJson(),
        'removed': true,
      });
    }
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
      // toJson carries the new codeCompact, so the fresh code
      // redeems on the person's own device too.
      final status = await _sync('trip_assignments', next.assignmentId,
          <String, dynamic>{...next.toJson(), 'removed': false});
      next = next.copyWith(syncStatus: status);
      _assignments = mergeAssignment(_assignments, next);
      await _save();
    }
    return next!;
  }

  Future<void> revokeCode(String assignmentId) async {
    await _ensureLoaded();
    TripAssignment? revoked;
    _assignments = [
      for (final a in _assignments)
        if (a.assignmentId == assignmentId)
          revoked = a.copyWith(revoked: true)
        else
          a,
    ];
    await _save();
    if (revoked != null) {
      final status =
          await _sync('trip_assignments', assignmentId, revoked.toJson());
      // A revocation that never reached Firestore is only local:
      // say so honestly instead of keeping a stale 'synced'.
      revoked = revoked.copyWith(syncStatus: status);
      _assignments = mergeAssignment(_assignments, revoked);
      await _save();
    }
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

  /// Canonical dashed form of an 11-character compact trip code
  /// (e.g. STU7K2P9QX4 -> STU-7K2P-9QX4), as stored in `code` /
  /// `parentCode`. Other lengths come back unchanged.
  static String canonicalCode(String compact) => compact.length == 11
      ? '${compact.substring(0, 3)}-${compact.substring(3, 7)}-'
          '${compact.substring(7)}'
      : compact;

  /// Finds an assignment in Firestore by the entered code, for a
  /// person redeeming on their own device where Admin never created
  /// anything. Tries the person's own code first, then the parent
  /// code on a student assignment. Assignments synced before
  /// v0.14.4 have no compact fields, so the canonical dashed code
  /// is tried as a fallback. Throws when Firestore cannot be
  /// reached or refuses the read, so the caller can report offline
  /// instead of a false "not found".
  Future<({TripAssignment assignment, HumrahTrip? trip, bool isParentCode})?>
      _fetchRemoteAssignment(String compact) async {
    final db = FirebaseFirestore.instance;
    Future<QuerySnapshot<Map<String, dynamic>>> query(
            String field, Object value) =>
        db
            .collection('trip_assignments')
            .where(field, isEqualTo: value)
            .limit(1)
            .get()
            .timeout(const Duration(seconds: 8));

    var isParentCode = false;
    var snap = await query('codeCompact', compact);
    if (snap.docs.isEmpty) {
      snap = await query('parentCodeCompact', compact);
      isParentCode = snap.docs.isNotEmpty;
    }
    if (snap.docs.isEmpty && compact.length == 11) {
      final canonical = canonicalCode(compact);
      snap = await query('code', canonical);
      if (snap.docs.isEmpty) {
        snap = await query('parentCode', canonical);
        isParentCode = snap.docs.isNotEmpty;
      }
    }
    if (snap.docs.isEmpty) return null;

    final data = snap.docs.first.data();
    var assignment = TripAssignment.fromJson(<String, dynamic>{
      'assignmentId': snap.docs.first.id,
      ...data,
    }).copyWith(syncStatus: 'synced');
    if (data['removed'] == true && !assignment.revoked) {
      assignment = assignment.copyWith(revoked: true);
    }
    HumrahTrip? trip;
    if (assignment.tripId.isNotEmpty) {
      final tripSnap = await db
          .collection('trips')
          .doc(assignment.tripId)
          .get()
          .timeout(const Duration(seconds: 8));
      final tripData = tripSnap.data();
      if (tripSnap.exists && tripData != null) {
        trip = HumrahTrip.fromJson(
                <String, dynamic>{'tripId': tripSnap.id, ...tripData})
            .copyWith(syncStatus: 'synced');
      }
    }
    return (assignment: assignment, trip: trip, isParentCode: isParentCode);
  }

  /// Redeems a trip code (or a student's parent code). The same
  /// person may redeem again after sign-out with the same email; a
  /// different email cannot take over a redeemed code.
  ///
  /// A code Admin issued on another device is found in Firestore
  /// (signed-in redemption) and merged onto this device first, so
  /// the same revoked / trip-active / identifier / already-used
  /// checks then run exactly as for a local code.
  Future<RedeemResult> redeemCode(String code, String identifier,
      {String? email}) async {
    await _ensureLoaded();
    final compact = TripAssignment.compact(code);
    if (compact.length < 8) {
      return const RedeemResult(error: RedeemError.badFormat);
    }
    // Parent code on a student assignment opens the parent portion
    // for that one child on that one trip.
    var student = _assignments
        .where((a) =>
            a.parentCode != null &&
            TripAssignment.compact(a.parentCode!) == compact)
        .firstOrNull;
    var assignment = _assignments
        .where((a) => TripAssignment.compact(a.code) == compact)
        .firstOrNull;
    if (student == null && assignment == null) {
      if (!_online) {
        return const RedeemResult(error: RedeemError.notFound);
      }
      final ({
        TripAssignment assignment,
        HumrahTrip? trip,
        bool isParentCode
      })? remote;
      try {
        remote = await _fetchRemoteAssignment(compact);
      } catch (_) {
        // The code may well exist on Admin's device; this device
        // simply could not check. Say offline, not not-found.
        return const RedeemResult(error: RedeemError.offline);
      }
      if (remote == null) {
        return const RedeemResult(error: RedeemError.notFound);
      }
      if (remote.trip != null) {
        _trips = mergeTrip(_trips, remote.trip!);
      }
      _assignments = mergeAssignment(_assignments, remote.assignment);
      await _save();
      if (remote.isParentCode) {
        student = remote.assignment;
      } else {
        assignment = remote.assignment;
      }
    }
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
    final found = assignment;
    if (found == null) {
      return const RedeemResult(error: RedeemError.notFound);
    }
    if (found.revoked) {
      return const RedeemResult(error: RedeemError.revoked);
    }
    final trip = tripById(found.tripId);
    if (trip == null || !trip.isActive) {
      return const RedeemResult(error: RedeemError.expired);
    }
    if (!_identifierMatches(found, identifier, email)) {
      return const RedeemResult(error: RedeemError.mismatch);
    }
    final redeemer = (email ?? identifier).trim().toLowerCase();
    if (found.redeemedBy != null &&
        found.redeemedBy!.toLowerCase() != redeemer) {
      return const RedeemResult(error: RedeemError.alreadyUsed);
    }
    final updated =
        found.copyWith(redeemedBy: redeemer, redeemedAt: DateTime.now());
    _assignments = mergeAssignment(_assignments, updated);
    await _save();
    final status =
        await _sync('trip_assignments', updated.assignmentId, updated.toJson());
    if (status == 'syncFailed') {
      _assignments =
          mergeAssignment(_assignments, updated.copyWith(syncStatus: status));
      await _save();
    }
    return RedeemResult(
      role: found.role,
      identifier: found.role == UserRole.parent
          ? (found.childIdentifier ?? found.identifier)
          : found.identifier,
      workspaceId: found.universityId,
      tripId: found.tripId,
      childIdentifier: found.role == UserRole.parent
          ? (found.childIdentifier ?? found.identifier)
          : null,
    );
  }
}
