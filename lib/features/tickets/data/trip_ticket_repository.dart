import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/firebase_config.dart';
import '../../auth/auth_service.dart';
import '../domain/trip_ticket.dart';

/// Stores unique trip tickets and duplicate-scan alerts.
///
/// IDs come from a persistent counter that only ever increases, so an
/// ID is never reused even after expiry or cancellation. Signed-in
/// writes also go to Firestore `tickets/{ticketId}` and
/// `scan_alerts/{autoId}` best-effort; demo stays local and labelled.
class TripTicketRepository {
  const TripTicketRepository();

  static const String _ticketsKey = 'humrah_trip_tickets_v1';
  static const String _counterKey = 'humrah_ticket_counter_v1';
  static const String _alertsKey = 'humrah_scan_alerts_v1';

  Future<List<TripTicket>> tickets() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_ticketsKey);
    if (raw == null) return <TripTicket>[];
    try {
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => TripTicket.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return <TripTicket>[];
    }
  }

  Future<void> _save(List<TripTicket> tickets) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _ticketsKey, jsonEncode(tickets.map((t) => t.toJson()).toList()));
  }

  /// Tickets visible to [auth]: office/teacher/driver see all on this
  /// device; student/parent see ONLY their own (parent = child's ID).
  Future<List<TripTicket>> visibleTickets(AuthService auth) async {
    // Old sample tickets never show again (demo removed in v0.14.0).
    final all = (await tickets()).where((t) => !t.isSample).toList();
    return switch (auth.role) {
      // Admin sees the workspace; teacher/driver only their trip.
      UserRole.office => all
          .where((t) =>
              auth.workspaceId == null ||
              t.universityId == null ||
              t.universityId == auth.workspaceId)
          .toList(),
      UserRole.teacher || UserRole.driver => auth.tripId == null
          ? all
          : all.where((t) => t.tripId == auth.tripId).toList(),
      UserRole.student => all
          .where((t) =>
              t.studentId.toLowerCase() ==
                  (auth.verifiedIdentifier ?? '').toLowerCase() &&
              (auth.tripId == null || t.tripId == auth.tripId))
          .toList(),
      UserRole.parent => all
          .where((t) =>
              t.studentId.toLowerCase() ==
                  (auth.childIdentifier ?? auth.verifiedIdentifier ?? '')
                      .toLowerCase() &&
              (auth.tripId == null || t.tripId == auth.tripId))
          .toList(),
      null => <TripTicket>[],
    };
  }

  bool get _online {
    if (!FirebaseConfig.isInitialised) return false;
    try {
      return FirebaseAuth.instance.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  /// Demo: one office-allotted sample ticket, persisted so student,
  /// teacher scan and parent-code flows all work on the same ticket.
  Future<TripTicket> ensureDemoTicket() async {
    final all = await tickets();
    // Keep a USED sample too: re-scanning it must read ALREADY USED,
    // never silently recreate a fresh active sample.
    final existing = all.where((t) => t.isSample).firstOrNull;
    if (existing != null) return existing;
    final sample = TripTicket.sample();
    await _save([sample, ...all]);
    return sample;
  }

  /// Demo reset: fresh sample ticket so the owner can try verify again.
  Future<TripTicket> resetDemoTicket() async {
    final all = await tickets();
    final kept = all.where((t) => !t.isSample).toList();
    final sample = TripTicket.sample();
    await _save([sample, ...kept]);
    final alerts = await this.alerts();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _alertsKey,
        jsonEncode(alerts
            .where((a) => a.ticketId != sample.ticketId)
            .map((a) => a.toJson())
            .toList()));
    return sample;
  }

  Future<bool> _syncTicket(TripTicket ticket) async {
    if (!_online || ticket.isSample) return false;
    try {
      await FirebaseFirestore.instance
          .collection('tickets')
          .doc(ticket.ticketId)
          .set(ticket.toJson())
          .timeout(const Duration(seconds: 8));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Allots a trip ticket. ONLY Admin/Transport Office allots, to a
  /// student for a trip. Students/parents/guests can never create a
  /// ticket. Demo office allots sample tickets.
  Future<TripTicket> allotTicket({
    required AuthService auth,
    required String studentName,
    required String studentId,
    required String routeId,
    required String routeName,
    required String from,
    required String to,
    required DateTime tripAt,
    String? seat,
    bool paymentPaid = false,
    int paymentAmountPkr = 0,
    String? receiptNo,
    String? tripId,
    String? universityId,
  }) async {
    if (auth.role != UserRole.office) {
      throw StateError(
          'Only Admin/Transport Office can allot tickets. Students '
          'cannot create their own ticket.');
    }
    final prefs = await SharedPreferences.getInstance();
    final counter = (prefs.getInt(_counterKey) ?? 0) + 1;
    await prefs.setInt(_counterKey, counter);
    const sample = false;
    var ticket = TripTicket(
      ticketId:
          'TKT-${counter.toString().padLeft(6, '0')}-${DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase()}',
      secret: TripTicket.newSecret(),
      studentName: studentName,
      studentId: studentId,
      routeId: routeId,
      routeName: routeName,
      from: from,
      to: to,
      tripAt: tripAt,
      seat: seat,
      paymentPaid: paymentPaid,
      paymentAmountPkr: paymentAmountPkr,
      receiptNo: receiptNo,
      isSample: sample,
      parentLinkCode:
          'PAR-${TripTicket.newSecret().substring(0, 4).toUpperCase()}-${TripTicket.newSecret().substring(0, 4).toUpperCase()}',
      tripId: tripId,
      universityId: universityId,
    );
    final synced = await _syncTicket(ticket);
    ticket = ticket.copyWith(syncStatus: synced ? 'synced' : 'syncFailed');
    final all = await tickets();
    all.insert(0, ticket);
    await _save(all);
    return ticket;
  }

  /// Teacher/conductor verifies boarding: ticket becomes USED at once.
  Future<TripTicket> verifyBoarding(String ticketId, String verifiedBy) async {
    final all = await tickets();
    TripTicket? updated;
    final next = <TripTicket>[];
    for (final t in all) {
      if (t.ticketId == ticketId && !t.isUsed) {
        updated = t.copyWith(
          status: 'used',
          verifiedBy: verifiedBy,
          verifiedAt: DateTime.now(),
        );
        next.add(updated);
      } else {
        next.add(t);
      }
    }
    if (updated == null) {
      throw StateError('Ticket not found or already used.');
    }
    await _save(next);
    await _syncTicket(updated);
    return updated;
  }

  Future<List<DuplicateScanAlert>> alerts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_alertsKey);
    if (raw == null) return <DuplicateScanAlert>[];
    try {
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => DuplicateScanAlert.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return <DuplicateScanAlert>[];
    }
  }

  /// Records a duplicate scan locally and in Firestore `scan_alerts`.
  Future<DuplicateScanAlert> recordDuplicateScan(
      TripTicket ticket, String scannedBy) async {
    final alert = DuplicateScanAlert(
      ticketId: ticket.ticketId,
      studentName: ticket.studentName,
      studentId: ticket.studentId,
      scannedAt: DateTime.now(),
      scannedBy: scannedBy,
    );
    final all = await alerts();
    all.insert(0, alert);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _alertsKey, jsonEncode(all.map((a) => a.toJson()).toList()));
    if (_online) {
      try {
        await FirebaseFirestore.instance
            .collection('scan_alerts')
            .add(alert.toJson())
            .timeout(const Duration(seconds: 8));
      } catch (_) {}
    }
    return alert;
  }
}
