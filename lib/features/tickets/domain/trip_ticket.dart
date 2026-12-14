import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// One unique trip ticket allotted to one student.
///
/// Ticket IDs are never reused, even after expiry or cancellation: the
/// repository keeps a persistent counter and every new ticket gets a
/// new ID. The QR code is dynamic: it rotates every
/// [TripTicket.rotationSeconds] seconds from the ticket secret and the
/// current time window, so a WhatsApp screenshot's QR expires within
/// 30 seconds. Production should use server-signed rotating tokens.
class TripTicket {
  const TripTicket({
    required this.ticketId,
    required this.secret,
    required this.studentName,
    required this.studentId,
    required this.routeId,
    required this.routeName,
    required this.from,
    required this.to,
    required this.tripAt,
    this.seat,
    this.paymentPaid = false,
    this.paymentAmountPkr = 0,
    this.receiptNo,
    this.status = 'active',
    this.verifiedBy,
    this.verifiedAt,
    this.isSample = false,
    this.syncStatus = 'local',
    this.parentLinkCode,
    this.tripId,
    this.universityId,
  });

  static const int rotationSeconds = 30;
  static const String typeTag = 'humrah-ticket';

  final String ticketId;
  final String secret;
  final String studentName;
  final String studentId;
  final String routeId;
  final String routeName;
  final String from;
  final String to;
  final DateTime tripAt;
  final String? seat;
  final bool paymentPaid;
  final int paymentAmountPkr;
  final String? receiptNo;

  /// active | used | cancelled
  final String status;
  final String? verifiedBy;
  final DateTime? verifiedAt;
  final bool isSample;
  final String syncStatus;

  /// Stable parent-link code for THIS ticket, fixed at allotment and
  /// unchanged across views until admin regenerates it.
  final String? parentLinkCode;

  /// Trip this ticket belongs to (null for a plain route ticket).
  final String? tripId;
  final String? universityId;

  String get stableParentLinkCode =>
      parentLinkCode ??
      'PAR-${sha256.convert(utf8.encode('parent|$ticketId|$secret')).toString().substring(0, 4).toUpperCase()}-${sha256.convert(utf8.encode('parent2|$ticketId|$secret')).toString().substring(0, 4).toUpperCase()}';

  bool get isUsed => status == 'used';

  static int windowFor(DateTime now) =>
      now.millisecondsSinceEpoch ~/ (rotationSeconds * 1000);

  static int secondsLeftInWindow(DateTime now) =>
      rotationSeconds - (now.millisecondsSinceEpoch ~/ 1000) % rotationSeconds;

  String tokenForWindow(int window) {
    return sha256
        .convert(utf8.encode('$secret|$ticketId|$window'))
        .toString()
        .substring(0, 24);
  }

  /// Dynamic QR payload for the current 30-second window.
  String qrPayload(DateTime now) {
    final window = windowFor(now);
    return jsonEncode(<String, dynamic>{
      'type': typeTag,
      'v': 1,
      'ticketId': ticketId,
      'window': window,
      'token': tokenForWindow(window),
      'sample': isSample,
      'tripId': tripId,
    });
  }

  static bool looksLikeTripTicket(String code) => code.contains('"$typeTag"');

  TripTicket copyWith({
    String? status,
    String? verifiedBy,
    DateTime? verifiedAt,
    String? syncStatus,
    String? parentLinkCode,
    String? tripId,
    String? universityId,
  }) {
    return TripTicket(
      ticketId: ticketId,
      secret: secret,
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
      status: status ?? this.status,
      verifiedBy: verifiedBy ?? this.verifiedBy,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      isSample: isSample,
      syncStatus: syncStatus ?? this.syncStatus,
      parentLinkCode: parentLinkCode ?? this.parentLinkCode,
      tripId: tripId ?? this.tripId,
      universityId: universityId ?? this.universityId,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'ticketId': ticketId,
        'secret': secret,
        'studentName': studentName,
        'studentId': studentId,
        'routeId': routeId,
        'routeName': routeName,
        'from': from,
        'to': to,
        'tripAt': tripAt.toIso8601String(),
        'seat': seat,
        'paymentPaid': paymentPaid,
        'paymentAmountPkr': paymentAmountPkr,
        'receiptNo': receiptNo,
        'status': status,
        'verifiedBy': verifiedBy,
        'verifiedAt': verifiedAt?.toIso8601String(),
        'isSample': isSample,
        'syncStatus': syncStatus,
        'parentLinkCode': stableParentLinkCode,
        'tripId': tripId,
        'universityId': universityId,
      };

  factory TripTicket.fromJson(Map<String, dynamic> json) {
    return TripTicket(
      ticketId: json['ticketId'] as String,
      secret: json['secret'] as String? ?? '',
      studentName: json['studentName'] as String? ?? '',
      studentId: json['studentId'] as String? ?? '',
      routeId: json['routeId'] as String? ?? '',
      routeName: json['routeName'] as String? ?? '',
      from: json['from'] as String? ?? '',
      to: json['to'] as String? ?? '',
      tripAt:
          DateTime.tryParse(json['tripAt'] as String? ?? '') ?? DateTime.now(),
      seat: json['seat'] as String?,
      paymentPaid: json['paymentPaid'] as bool? ?? false,
      paymentAmountPkr: json['paymentAmountPkr'] as int? ?? 0,
      receiptNo: json['receiptNo'] as String?,
      status: json['status'] as String? ?? 'active',
      verifiedBy: json['verifiedBy'] as String?,
      verifiedAt: json['verifiedAt'] == null
          ? null
          : DateTime.tryParse(json['verifiedAt'] as String),
      isSample: json['isSample'] as bool? ?? false,
      syncStatus: json['syncStatus'] as String? ?? 'local',
      parentLinkCode: json['parentLinkCode'] as String?,
      tripId: json['tripId'] as String?,
      universityId: json['universityId'] as String?,
    );
  }

  static String newSecret() {
    final random = Random.secure();
    return List.generate(24, (_) => random.nextInt(16).toRadixString(16))
        .join();
  }

  factory TripTicket.sample() {
    return TripTicket(
      ticketId: 'TKT-SAMPLE-0001',
      secret: 'sample-secret-demo-only',
      studentName: 'Sample Student',
      studentId: 'SAMPLE-ID',
      routeId: 'route-b',
      routeName: 'Route B',
      from: 'Railway Station',
      to: 'Main Campus',
      tripAt: DateTime.now().add(const Duration(hours: 2)),
      seat: '12A',
      paymentPaid: true,
      paymentAmountPkr: 500,
      isSample: true,
      parentLinkCode: 'PAR-DEMO-0001',
    );
  }
}

enum TripTicketValidation {
  valid,
  expiredScreenshot,
  alreadyUsed,
  cancelled,
  sample,
  tampered,
  unknownTicket,
  wrongTrip,
  badFormat,
}

class TripTicketScan {
  const TripTicketScan(this.status, {this.ticket});
  final TripTicketValidation status;
  final TripTicket? ticket;
}

/// Validates a scanned dynamic ticket QR against known tickets.
class TripTicketValidator {
  /// Manual entry by ticket ID (TKT-...) typed by the teacher when the
  /// camera cannot scan. Same checks as QR minus the rotating token:
  /// wrong trip, already used, cancelled, sample.
  TripTicketScan validateTicketId(
    String ticketId,
    List<TripTicket> tickets, {
    String? onlyTripId,
  }) {
    final id = ticketId.trim().toUpperCase();
    final ticket =
        tickets.where((t) => t.ticketId.toUpperCase() == id).firstOrNull;
    if (ticket == null) {
      return const TripTicketScan(TripTicketValidation.unknownTicket);
    }
    if (onlyTripId != null && ticket.tripId != onlyTripId) {
      return TripTicketScan(TripTicketValidation.wrongTrip, ticket: ticket);
    }
    if (ticket.isUsed) {
      return TripTicketScan(TripTicketValidation.alreadyUsed, ticket: ticket);
    }
    if (ticket.isSample) {
      return TripTicketScan(TripTicketValidation.sample, ticket: ticket);
    }
    if (ticket.status == 'cancelled') {
      return TripTicketScan(TripTicketValidation.cancelled, ticket: ticket);
    }
    return TripTicketScan(TripTicketValidation.valid, ticket: ticket);
  }

  TripTicketScan validate(
    String code,
    List<TripTicket> tickets, {
    DateTime? now,
    bool allowSample = false,
    String? onlyTripId,
  }) {
    Map<String, dynamic> json;
    try {
      final decoded = jsonDecode(code.trim());
      if (decoded is! Map<String, dynamic>) {
        return const TripTicketScan(TripTicketValidation.badFormat);
      }
      json = decoded;
    } catch (_) {
      return const TripTicketScan(TripTicketValidation.badFormat);
    }
    if (json['type'] != TripTicket.typeTag) {
      return const TripTicketScan(TripTicketValidation.badFormat);
    }
    final ticket =
        tickets.where((t) => t.ticketId == json['ticketId']).firstOrNull;
    if (ticket == null) {
      return const TripTicketScan(TripTicketValidation.unknownTicket);
    }
    // Trip isolation: a teacher of trip A can never verify trip B.
    if (onlyTripId != null && ticket.tripId != onlyTripId) {
      return TripTicketScan(TripTicketValidation.wrongTrip, ticket: ticket);
    }
    final window = json['window'] as int? ?? -1;
    final current = TripTicket.windowFor(now ?? DateTime.now());
    if (json['token'] != ticket.tokenForWindow(window)) {
      return TripTicketScan(TripTicketValidation.tampered, ticket: ticket);
    }
    // Used wins over window/sample so a re-scan always reads
    // EXPIRED / ALREADY USED, even after the 30s window passes.
    if (ticket.isUsed) {
      return TripTicketScan(TripTicketValidation.alreadyUsed, ticket: ticket);
    }
    if (window != current) {
      return TripTicketScan(TripTicketValidation.expiredScreenshot,
          ticket: ticket);
    }
    // Demo sample tickets ARE verifiable once in demo so the owner can
    // try the whole flow; outside demo a sample is never valid.
    if ((ticket.isSample || json['sample'] == true) && !allowSample) {
      return TripTicketScan(TripTicketValidation.sample, ticket: ticket);
    }
    if (ticket.status == 'cancelled') {
      return TripTicketScan(TripTicketValidation.cancelled, ticket: ticket);
    }
    return TripTicketScan(TripTicketValidation.valid, ticket: ticket);
  }
}

/// A duplicate-scan alert for the teacher and admin.
class DuplicateScanAlert {
  const DuplicateScanAlert({
    required this.ticketId,
    required this.studentName,
    required this.studentId,
    required this.scannedAt,
    required this.scannedBy,
  });
  final String ticketId;
  final String studentName;
  final String studentId;
  final DateTime scannedAt;
  final String scannedBy;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'ticketId': ticketId,
        'studentName': studentName,
        'studentId': studentId,
        'scannedAt': scannedAt.toIso8601String(),
        'scannedBy': scannedBy,
        'kind': 'duplicate_scan',
      };

  factory DuplicateScanAlert.fromJson(Map<String, dynamic> json) {
    return DuplicateScanAlert(
      ticketId: json['ticketId'] as String? ?? '',
      studentName: json['studentName'] as String? ?? '',
      studentId: json['studentId'] as String? ?? '',
      scannedAt: DateTime.tryParse(json['scannedAt'] as String? ?? '') ??
          DateTime.now(),
      scannedBy: json['scannedBy'] as String? ?? '',
    );
  }
}
