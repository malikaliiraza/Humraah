import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/firebase_config.dart';
import 'auth_service.dart';

/// A verification invite sent by the transport office.
///
/// Selecting a role never opens that portion of Humrah. A real role
/// opens only after Google sign-in plus redeeming an invite code the
/// office issued to that person's student ID or email. Codes are
/// single-use and expire after [InviteCode.validDays] days.
///
/// Storage: Firestore `invites/{code}` + `users/{uid}` when signed in;
/// demo invites live in local storage and are labelled demo. Client
/// redemption is demo-grade — production should redeem atomically in a
/// Cloud Function so a code cannot be raced or forged client-side.
class InviteCode {
  const InviteCode({
    required this.code,
    required this.role,
    required this.identifier,
    required this.createdAt,
    required this.expiresAt,
    this.redeemedBy,
    this.redeemedAt,
    this.revoked = false,
    this.isDemo = false,
  });

  static const int validDays = 7;

  final String code;
  final UserRole role;

  /// Student ID or email the invite was issued to.
  final String identifier;
  final DateTime createdAt;
  final DateTime expiresAt;
  final String? redeemedBy;
  final DateTime? redeemedAt;
  final bool revoked;
  final bool isDemo;

  bool get isUsed => redeemedBy != null;
  bool isExpiredAt(DateTime now) => now.isAfter(expiresAt);
  bool get isActive => !revoked && !isUsed && !isExpiredAt(DateTime.now());

  String get statusKey {
    if (revoked) return 'revoked';
    if (isUsed) return 'redeemed';
    if (isExpiredAt(DateTime.now())) return 'expired';
    return 'active';
  }

  InviteCode copyWith(
      {String? redeemedBy, DateTime? redeemedAt, bool? revoked}) {
    return InviteCode(
      code: code,
      role: role,
      identifier: identifier,
      createdAt: createdAt,
      expiresAt: expiresAt,
      redeemedBy: redeemedBy ?? this.redeemedBy,
      redeemedAt: redeemedAt ?? this.redeemedAt,
      revoked: revoked ?? this.revoked,
      isDemo: isDemo,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'code': code,
        'role': role.name,
        'identifier': identifier,
        'createdAt': createdAt.toIso8601String(),
        'expiresAt': expiresAt.toIso8601String(),
        'redeemedBy': redeemedBy,
        'redeemedAt': redeemedAt?.toIso8601String(),
        'revoked': revoked,
        'isDemo': isDemo,
      };

  factory InviteCode.fromJson(Map<String, dynamic> json) {
    DateTime parse(Object? v) =>
        DateTime.tryParse(v as String? ?? '') ?? DateTime.now();
    return InviteCode(
      code: json['code'] as String,
      role: UserRole.fromName(json['role'] as String?) ?? UserRole.student,
      identifier: json['identifier'] as String? ?? '',
      createdAt: parse(json['createdAt']),
      expiresAt: parse(json['expiresAt']),
      redeemedBy: json['redeemedBy'] as String?,
      redeemedAt: json['redeemedAt'] == null
          ? null
          : DateTime.tryParse(json['redeemedAt'] as String),
      revoked: json['revoked'] as bool? ?? false,
      isDemo: json['isDemo'] as bool? ?? false,
    );
  }

  /// WhatsApp-ready invite message.
  String shareMessage({required bool urdu}) {
    if (urdu) {
      return 'ہمراہ تصدیقی کوڈ: $code\n'
          'یہ کوڈ ٹرانسپورٹ آفس نے $identifier کے لیے جاری کیا ہے۔ '
          'Google سے سائن ان کریں، پھر یہ کوڈ درج کریں۔ '
          'کوڈ صرف ایک بار استعمال ہوگا اور 7 دن میں ختم ہو جائے گا۔ '
          'https://hum-raah.web.app';
    }
    return 'Humrah verification code: $code\n'
        'Issued by the transport office for $identifier. '
        'Sign in with Google, then enter this code. '
        'Single use, expires in 7 days. https://hum-raah.web.app';
  }
}

enum RedeemError { notFound, expired, alreadyUsed, revoked, mismatch, offline }

class RedeemResult {
  const RedeemResult({this.role, this.identifier, this.error});
  final UserRole? role;
  final String? identifier;
  final RedeemError? error;
  bool get ok => role != null && error == null;
}

/// Creates, lists, revokes and redeems invites.
class InviteService {
  InviteService({SharedPreferences? prefs}) : _prefs = prefs;

  static const String _localKey = 'humrah_invites_v1';
  final SharedPreferences? _prefs;
  final Random _random = Random.secure();

  Future<SharedPreferences> get _store async =>
      _prefs ?? await SharedPreferences.getInstance();

  /// Readable code like HUM-7K2P-9QX4 (no ambiguous characters).
  String generateCode() {
    const alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    String group() =>
        List.generate(4, (_) => alphabet[_random.nextInt(alphabet.length)])
            .join();
    return 'HUM-${group()}-${group()}';
  }

  static String normalizeCode(String code) =>
      code.trim().toUpperCase().replaceAll(' ', '');

  static bool identifierMatches(String issuedTo, String entered,
      {String? email}) {
    final a = issuedTo.trim().toLowerCase();
    if (a.isEmpty) return false;
    if (a == entered.trim().toLowerCase()) return true;
    if (email != null && a == email.trim().toLowerCase()) return true;
    return false;
  }

  /// Pure redemption check, shared by local demo and Firestore paths.
  static RedeemError? checkRedeemable(
    InviteCode? invite, {
    required String identifier,
    String? email,
    DateTime? now,
  }) {
    if (invite == null) return RedeemError.notFound;
    if (invite.revoked) return RedeemError.revoked;
    if (invite.isUsed) return RedeemError.alreadyUsed;
    if (invite.isExpiredAt(now ?? DateTime.now())) {
      return RedeemError.expired;
    }
    if (!identifierMatches(invite.identifier, identifier, email: email)) {
      return RedeemError.mismatch;
    }
    return null;
  }

  Future<List<InviteCode>> localInvites() async {
    final prefs = await _store;
    final raw = prefs.getString(_localKey);
    if (raw == null) return <InviteCode>[];
    try {
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => InviteCode.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return <InviteCode>[];
    }
  }

  Future<void> _saveLocal(List<InviteCode> invites) async {
    final prefs = await _store;
    await prefs.setString(
        _localKey, jsonEncode(invites.map((i) => i.toJson()).toList()));
  }

  bool get _online {
    if (!FirebaseConfig.isInitialised) return false;
    try {
      return FirebaseAuth.instance.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  /// Creates an invite. Verified office invites also write to Firestore
  /// `invites/{code}`; demo invites stay local and are labelled demo.
  Future<InviteCode> createInvite({
    required UserRole role,
    required String identifier,
    required bool demo,
  }) async {
    final now = DateTime.now();
    final invite = InviteCode(
      code: generateCode(),
      role: role,
      identifier: identifier.trim(),
      createdAt: now,
      expiresAt: now.add(const Duration(days: InviteCode.validDays)),
      isDemo: demo,
    );
    final invites = await localInvites();
    invites.insert(0, invite);
    await _saveLocal(invites);
    if (!demo && _online) {
      try {
        await FirebaseFirestore.instance
            .collection('invites')
            .doc(invite.code)
            .set(invite.toJson())
            .timeout(const Duration(seconds: 8));
      } catch (_) {
        // Local record remains; office can re-share the code.
      }
    }
    return invite;
  }

  Future<void> revokeInvite(String code) async {
    final invites = await localInvites();
    await _saveLocal([
      for (final i in invites) i.code == code ? i.copyWith(revoked: true) : i,
    ]);
    if (_online) {
      try {
        await FirebaseFirestore.instance.collection('invites').doc(code).set(
            {'revoked': true},
            SetOptions(merge: true)).timeout(const Duration(seconds: 8));
      } catch (_) {}
    }
  }

  /// Redeems a demo invite locally. Demo redemption never grants real
  /// access; it only previews that role with sample data.
  Future<RedeemResult> redeemDemo(String code, String identifier) async {
    final normalized = normalizeCode(code);
    final invites = await localInvites();
    final invite = invites.where((i) => i.code == normalized).firstOrNull;
    final error = checkRedeemable(invite, identifier: identifier);
    if (error != null) return RedeemResult(error: error);
    await _saveLocal([
      for (final i in invites)
        i.code == normalized
            ? i.copyWith(redeemedBy: 'demo', redeemedAt: DateTime.now())
            : i,
    ]);
    return RedeemResult(role: invite!.role, identifier: invite.identifier);
  }

  /// Redeems a real invite for the signed-in user: checks
  /// `invites/{code}`, marks it used and writes `users/{uid}`.
  Future<RedeemResult> redeemForCurrentUser(
      String code, String identifier) async {
    if (!_online) return const RedeemResult(error: RedeemError.offline);
    final user = FirebaseAuth.instance.currentUser!;
    final normalized = normalizeCode(code);
    try {
      final ref =
          FirebaseFirestore.instance.collection('invites').doc(normalized);
      final snap = await ref.get().timeout(const Duration(seconds: 8));
      final invite = snap.exists
          ? InviteCode.fromJson(
              <String, dynamic>{'code': normalized, ...?snap.data()})
          : null;
      final error =
          checkRedeemable(invite, identifier: identifier, email: user.email);
      if (error != null) return RedeemResult(error: error);
      final batch = FirebaseFirestore.instance.batch();
      batch.set(
          ref,
          {
            'redeemedBy': user.uid,
            'redeemedAt': DateTime.now().toIso8601String(),
          },
          SetOptions(merge: true));
      batch.set(FirebaseFirestore.instance.collection('users').doc(user.uid), {
        'role': invite!.role.name,
        'identifier': invite.identifier,
        'email': user.email,
        'verifiedAt': DateTime.now().toIso8601String(),
        'inviteCode': normalized,
      });
      await batch.commit().timeout(const Duration(seconds: 8));
      return RedeemResult(role: invite.role, identifier: invite.identifier);
    } catch (_) {
      return const RedeemResult(error: RedeemError.offline);
    }
  }

  /// Verified role record for the signed-in user, if one exists.
  Future<({UserRole role, String identifier})?> verifiedRecord() async {
    if (!_online) return null;
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final snap = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get()
          .timeout(const Duration(seconds: 8));
      final data = snap.data();
      final role = UserRole.fromName(data?['role'] as String?);
      if (role == null) return null;
      return (role: role, identifier: data?['identifier'] as String? ?? '');
    } catch (_) {
      return null;
    }
  }
}
