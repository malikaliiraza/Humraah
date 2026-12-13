import '../../../core/app_localization.dart';

/// A semester bus pass, issued by the transport office only.
///
/// Students cannot create or edit a pass or set their own fee: anyone
/// could otherwise make a fake pass. The office issues the pass after
/// fee verification (name, student id, route, semester, fee, receipt),
/// it is valid for one semester ([semesterLengthDays]) from issue, and
/// its QR carries a tamper-evident checksum (see PassQr). Students and
/// parents only view the issued pass; with no pass they see a clearly
/// labelled sample preview whose QR the scanner rejects.
///
/// When the office is signed in, the issued pass also syncs to
/// Firestore `passes/{passId}`; offline issuing still works locally and
/// the sync status is shown honestly.
class BusPass {
  const BusPass({
    required this.serial,
    required this.studentName,
    required this.studentId,
    required this.routeId,
    required this.routeName,
    required this.semesterLabel,
    required this.feeAmountPkr,
    this.feePaid = false,
    this.paidAt,
    this.paidVia,
    this.validFrom,
    this.validUntil,
    this.issuedBy,
    this.issuedAt,
    this.receiptNo,
    this.isSample = false,
    this.syncStatus = 'local',
  });

  /// Issuer tag for a real pass. Anything else (including legacy
  /// self-created passes with no issuer) is not valid for boarding.
  static const String officeIssuer = 'office';

  /// Unique pass serial, encoded in the pass QR code (e.g. "SRP-483920").
  final String serial;
  final String studentName;
  final String studentId;
  final String routeId;
  final String routeName;

  /// E.g. "Fall 2026" — typed by the student when setting the pass up.
  final String semesterLabel;

  /// Semester fee in PKR, as entered by the student. The sample default is
  /// [sampleFeePkr]; the university sets the real fee.
  final int feeAmountPkr;

  /// True once the fee has been recorded as paid on this device.
  final bool feePaid;

  /// When the fee was recorded as paid, if it was.
  final DateTime? paidAt;

  /// How the fee was paid (e.g. "JazzCash"), if it was.
  final String? paidVia;

  /// First day the pass is valid — the payment date.
  final DateTime? validFrom;

  /// Last day the pass is valid — one semester after the payment date.
  final DateTime? validUntil;

  /// Who issued the pass: [officeIssuer] for a real pass, null for a
  /// legacy self-created pass (not valid for boarding).
  final String? issuedBy;
  final DateTime? issuedAt;

  /// Fee receipt number recorded by the office, if any.
  final String? receiptNo;

  /// True for the labelled sample preview. Its QR is rejected.
  final bool isSample;

  /// 'local' (device only), 'synced' (Firestore), or 'syncFailed'.
  final String syncStatus;

  bool get isOfficeIssued => issuedBy == officeIssuer && !isSample;

  /// One semester of validity after the fee is paid.
  static const int semesterLengthDays = 180;

  /// Sample fee shown on the sample preview only. Students never type
  /// a fee; the office enters the real fee when issuing.
  static const int sampleFeePkr = 12000;

  /// The labelled sample preview shown when no pass has been issued.
  factory BusPass.sample() {
    final now = DateTime.now();
    return BusPass(
      serial: 'SAMPLE-0001',
      studentName: 'Sample Student',
      studentId: 'SAMPLE-ID',
      routeId: 'sample-route',
      routeName: 'Sample Route',
      semesterLabel: defaultSemesterLabel(now),
      feeAmountPkr: sampleFeePkr,
      feePaid: true,
      paidAt: now,
      validFrom: now,
      validUntil: now.add(const Duration(days: semesterLengthDays)),
      isSample: true,
    );
  }

  /// Payment methods a student can pick from when recording a payment —
  /// in the app's current language. JazzCash and EasyPaisa are proper
  /// names and stay the same in Urdu.
  static List<String> get paymentMethods {
    return AppLocalizations.current.paymentMethods;
  }

  /// "Fall 2026" for August–December, "Summer 2026" for June–July,
  /// "Spring 2026" for January–May — "خزاں 2026" / "گرمیاں 2026" /
  /// "بہار 2026" in Urdu.
  static String defaultSemesterLabel(DateTime date) {
    return AppLocalizations.current.defaultSemesterLabel(date);
  }

  /// True while the fee is paid and today is inside the validity window.
  bool get isActive {
    if (!feePaid || validFrom == null || validUntil == null) return false;
    final now = DateTime.now();
    return !now.isBefore(validFrom!) && !now.isAfter(validUntil!);
  }

  /// True once the validity window has passed (fee was paid).
  bool get isExpired {
    return feePaid && validUntil != null && DateTime.now().isAfter(validUntil!);
  }

  /// Whole days left before the pass expires; 0 when it is not active.
  int get daysLeft {
    if (!isActive || validUntil == null) return 0;
    return validUntil!.difference(DateTime.now()).inDays;
  }

  /// "Active", "Fee unpaid", "Expired", or "Paid" (paid but not yet valid)
  /// — in the app's current language.
  String get statusLabel {
    final l10n = AppLocalizations.current;
    if (isSample) return l10n.passStatusSample;
    if (!isOfficeIssued) return l10n.passStatusNotIssued;
    if (isActive) return l10n.passStatusActive;
    if (isExpired) return l10n.passStatusExpired;
    if (feePaid) return l10n.passStatusPaid;
    return l10n.passStatusFeeUnpaid;
  }

  static String _dayLabel(DateTime date) {
    return AppLocalizations.current.dateLabel(date);
  }

  String get validFromLabel {
    return validFrom == null ? '—' : _dayLabel(validFrom!);
  }

  String get validUntilLabel {
    return validUntil == null ? '—' : _dayLabel(validUntil!);
  }

  String get validRangeLabel {
    if (validFrom == null || validUntil == null) {
      return AppLocalizations.current.notValidYet;
    }
    return '$validFromLabel – $validUntilLabel';
  }

  String get paidAtLabel {
    return paidAt == null ? '—' : _dayLabel(paidAt!);
  }

  /// Returns a copy with the fee recorded as paid on [paidAt], valid for
  /// one semester from that day.
  BusPass recordPayment({
    required int amount,
    required String method,
    required DateTime paidAt,
  }) {
    final from = DateTime(paidAt.year, paidAt.month, paidAt.day);
    return copyWith(
      feeAmountPkr: amount,
      feePaid: true,
      paidAt: paidAt,
      paidVia: method,
      validFrom: from,
      validUntil: from.add(const Duration(days: semesterLengthDays)),
    );
  }

  BusPass copyWith({
    String? serial,
    String? studentName,
    String? studentId,
    String? routeId,
    String? routeName,
    String? semesterLabel,
    int? feeAmountPkr,
    bool? feePaid,
    DateTime? paidAt,
    String? paidVia,
    DateTime? validFrom,
    DateTime? validUntil,
    String? issuedBy,
    DateTime? issuedAt,
    String? receiptNo,
    bool? isSample,
    String? syncStatus,
  }) {
    return BusPass(
      serial: serial ?? this.serial,
      studentName: studentName ?? this.studentName,
      studentId: studentId ?? this.studentId,
      routeId: routeId ?? this.routeId,
      routeName: routeName ?? this.routeName,
      semesterLabel: semesterLabel ?? this.semesterLabel,
      feeAmountPkr: feeAmountPkr ?? this.feeAmountPkr,
      feePaid: feePaid ?? this.feePaid,
      paidAt: paidAt ?? this.paidAt,
      paidVia: paidVia ?? this.paidVia,
      validFrom: validFrom ?? this.validFrom,
      validUntil: validUntil ?? this.validUntil,
      issuedBy: issuedBy ?? this.issuedBy,
      issuedAt: issuedAt ?? this.issuedAt,
      receiptNo: receiptNo ?? this.receiptNo,
      isSample: isSample ?? this.isSample,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'serial': serial,
      'studentName': studentName,
      'studentId': studentId,
      'routeId': routeId,
      'routeName': routeName,
      'semesterLabel': semesterLabel,
      'feeAmountPkr': feeAmountPkr,
      'feePaid': feePaid,
      'paidAt': paidAt?.toIso8601String(),
      'paidVia': paidVia,
      'validFrom': validFrom?.toIso8601String(),
      'validUntil': validUntil?.toIso8601String(),
      'issuedBy': issuedBy,
      'issuedAt': issuedAt?.toIso8601String(),
      'receiptNo': receiptNo,
      'isSample': isSample,
      'syncStatus': syncStatus,
    };
  }

  factory BusPass.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(Object? value) {
      if (value is! String) return null;
      return DateTime.tryParse(value);
    }

    return BusPass(
      serial: json['serial'] as String,
      studentName: json['studentName'] as String,
      studentId: json['studentId'] as String,
      routeId: json['routeId'] as String,
      routeName: json['routeName'] as String,
      semesterLabel: json['semesterLabel'] as String,
      feeAmountPkr: json['feeAmountPkr'] as int,
      feePaid: json['feePaid'] as bool? ?? false,
      paidAt: parseDate(json['paidAt']),
      paidVia: json['paidVia'] as String?,
      validFrom: parseDate(json['validFrom']),
      validUntil: parseDate(json['validUntil']),
      issuedBy: json['issuedBy'] as String?,
      issuedAt: parseDate(json['issuedAt']),
      receiptNo: json['receiptNo'] as String?,
      isSample: json['isSample'] as bool? ?? false,
      syncStatus: json['syncStatus'] as String? ?? 'local',
    );
  }
}
