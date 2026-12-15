import 'dart:math';

import '../auth/auth_service.dart';

/// One trip is one separate unit of Humrah.
///
/// A trip has its own destination, date and times, route and stops,
/// bus, driver, teachers and students. Two trips on the same day at
/// the same time to different places are fully separate: different
/// people, different codes, different tickets, different buses. A
/// teacher or student of trip A cannot see or verify anything of
/// trip B. Only Admin creates trips and assigns people; every
/// assigned person gets a separate code for that trip and role only.
class HumrahTrip {
  const HumrahTrip({
    required this.tripId,
    required this.universityId,
    required this.destination,
    required this.purpose,
    required this.date,
    required this.departureTime,
    required this.returnTime,
    required this.routeName,
    required this.from,
    required this.to,
    required this.stops,
    required this.busNumber,
    this.driverName = '',
    this.status = 'active',
    this.createdBy = '',
    this.syncStatus = 'local',
  });

  final String tripId;
  final String universityId;
  final String destination;
  final String purpose;

  /// Trip day (date only matters).
  final DateTime date;

  /// Plain time labels the office enters, e.g. "8:00 AM".
  final String departureTime;
  final String returnTime;
  final String routeName;
  final String from;
  final String to;
  final List<String> stops;
  final String busNumber;
  final String driverName;

  /// active | cancelled | completed
  final String status;
  final String createdBy;

  /// local | synced | syncFailed — honest Firestore sync state.
  final String syncStatus;

  bool get isActive => status == 'active';

  String get title =>
      purpose.trim().isEmpty ? destination : '$destination — $purpose';

  HumrahTrip copyWith({
    String? destination,
    String? purpose,
    DateTime? date,
    String? departureTime,
    String? returnTime,
    String? routeName,
    String? from,
    String? to,
    List<String>? stops,
    String? busNumber,
    String? driverName,
    String? status,
    String? syncStatus,
  }) {
    return HumrahTrip(
      tripId: tripId,
      universityId: universityId,
      destination: destination ?? this.destination,
      purpose: purpose ?? this.purpose,
      date: date ?? this.date,
      departureTime: departureTime ?? this.departureTime,
      returnTime: returnTime ?? this.returnTime,
      routeName: routeName ?? this.routeName,
      from: from ?? this.from,
      to: to ?? this.to,
      stops: stops ?? this.stops,
      busNumber: busNumber ?? this.busNumber,
      driverName: driverName ?? this.driverName,
      status: status ?? this.status,
      createdBy: createdBy,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'tripId': tripId,
        'universityId': universityId,
        'destination': destination,
        'purpose': purpose,
        'date': date.toIso8601String(),
        'departureTime': departureTime,
        'returnTime': returnTime,
        'routeName': routeName,
        'from': from,
        'to': to,
        'stops': stops,
        'busNumber': busNumber,
        'driverName': driverName,
        'status': status,
        'createdBy': createdBy,
        'syncStatus': syncStatus,
      };

  factory HumrahTrip.fromJson(Map<String, dynamic> json) {
    return HumrahTrip(
      tripId: json['tripId'] as String? ?? '',
      universityId: json['universityId'] as String? ?? '',
      destination: json['destination'] as String? ?? '',
      purpose: json['purpose'] as String? ?? '',
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      departureTime: json['departureTime'] as String? ?? '',
      returnTime: json['returnTime'] as String? ?? '',
      routeName: json['routeName'] as String? ?? '',
      from: json['from'] as String? ?? '',
      to: json['to'] as String? ?? '',
      stops: ((json['stops'] as List<dynamic>?) ?? const [])
          .map((e) => '$e')
          .toList(),
      busNumber: json['busNumber'] as String? ?? '',
      driverName: json['driverName'] as String? ?? '',
      status: json['status'] as String? ?? 'active',
      createdBy: json['createdBy'] as String? ?? '',
      syncStatus: json['syncStatus'] as String? ?? 'local',
    );
  }
}

/// One person assigned to one trip in one role, with their own code.
///
/// The code opens only this trip, only in this role, only for the
/// identifier/email it was issued to. A student assignment also holds
/// the allotted ticket and the separate parent code for that student
/// on that trip.
class TripAssignment {
  const TripAssignment({
    required this.assignmentId,
    required this.tripId,
    required this.universityId,
    required this.personName,
    required this.identifier,
    required this.role,
    required this.code,
    this.email = '',
    this.ticketId,
    this.parentCode,
    this.childIdentifier,
    this.redeemedBy,
    this.redeemedAt,
    this.revoked = false,
    this.syncStatus = 'local',
  });

  final String assignmentId;
  final String tripId;
  final String universityId;
  final String personName;

  /// Student ID or email the code was issued to.
  final String identifier;
  final String email;
  final UserRole role;

  /// This person's own code for this trip, e.g. STU-7K2P-9QX4.
  final String code;

  /// Allotted ticket for a student assignment.
  final String? ticketId;

  /// Separate parent code on a student assignment.
  final String? parentCode;

  /// For a parent assignment: the child's student ID.
  final String? childIdentifier;
  final String? redeemedBy;
  final DateTime? redeemedAt;
  final bool revoked;
  final String syncStatus;

  bool get isRedeemed => redeemedBy != null;

  String get statusKey =>
      revoked ? 'revoked' : (isRedeemed ? 'redeemed' : 'active');

  TripAssignment copyWith({
    String? code,
    String? ticketId,
    String? parentCode,
    String? redeemedBy,
    DateTime? redeemedAt,
    bool? revoked,
    String? syncStatus,
    bool clearRedeemed = false,
  }) {
    return TripAssignment(
      assignmentId: assignmentId,
      tripId: tripId,
      universityId: universityId,
      personName: personName,
      identifier: identifier,
      email: email,
      role: role,
      code: code ?? this.code,
      ticketId: ticketId ?? this.ticketId,
      parentCode: parentCode ?? this.parentCode,
      childIdentifier: childIdentifier,
      redeemedBy: clearRedeemed ? null : (redeemedBy ?? this.redeemedBy),
      redeemedAt: clearRedeemed ? null : (redeemedAt ?? this.redeemedAt),
      revoked: revoked ?? this.revoked,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'assignmentId': assignmentId,
        'tripId': tripId,
        'universityId': universityId,
        'personName': personName,
        'identifier': identifier,
        'email': email,
        'role': role.name,
        'code': code,
        // Compact forms let Firestore find this assignment from the
        // code as entered on another device, dashes/case aside.
        'codeCompact': compact(code),
        'ticketId': ticketId,
        'parentCode': parentCode,
        'parentCodeCompact': parentCode == null ? null : compact(parentCode!),
        'childIdentifier': childIdentifier,
        'redeemedBy': redeemedBy,
        'redeemedAt': redeemedAt?.toIso8601String(),
        'revoked': revoked,
        'syncStatus': syncStatus,
      };

  factory TripAssignment.fromJson(Map<String, dynamic> json) {
    return TripAssignment(
      assignmentId: json['assignmentId'] as String? ?? '',
      tripId: json['tripId'] as String? ?? '',
      universityId: json['universityId'] as String? ?? '',
      personName: json['personName'] as String? ?? '',
      identifier: json['identifier'] as String? ?? '',
      email: json['email'] as String? ?? '',
      role: UserRole.fromName(json['role'] as String?) ?? UserRole.student,
      code: json['code'] as String? ?? '',
      ticketId: json['ticketId'] as String?,
      parentCode: json['parentCode'] as String?,
      childIdentifier: json['childIdentifier'] as String?,
      redeemedBy: json['redeemedBy'] as String?,
      redeemedAt: json['redeemedAt'] == null
          ? null
          : DateTime.tryParse(json['redeemedAt'] as String),
      revoked: json['revoked'] as bool? ?? false,
      syncStatus: json['syncStatus'] as String? ?? 'local',
    );
  }

  /// Role prefix so a code itself says whose it is.
  static String prefixFor(UserRole role) => switch (role) {
        UserRole.student => 'STU',
        UserRole.teacher => 'TCH',
        UserRole.driver => 'DRV',
        UserRole.parent => 'PAR',
        UserRole.office => 'ADM',
      };

  static String newCode(UserRole role, {Random? random}) {
    final r = random ?? Random.secure();
    const alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    String group() =>
        List.generate(4, (_) => alphabet[r.nextInt(alphabet.length)]).join();
    return '${prefixFor(role)}-${group()}-${group()}';
  }

  static String compact(String code) =>
      code.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
}
