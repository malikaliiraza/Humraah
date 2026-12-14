import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/firebase_config.dart';
import '../workspace/workspace_service.dart';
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

enum RedeemError {
  badFormat,
  notFound,
  expired,
  alreadyUsed,
  revoked,
  mismatch,
  offline
}

class RedeemResult {
  const RedeemResult(
      {this.role,
      this.identifier,
      this.error,
      this.isDemo = false,
      this.workspaceId,
      this.tripId,
      this.childIdentifier});
  final UserRole? role;
  final String? identifier;
  final RedeemError? error;
  final String? workspaceId;
  final String? tripId;
  final String? childIdentifier;

  /// True when a demo-office code was redeemed: that role opens as a
  /// labelled demo preview only, never as verified real access.
  final bool isDemo;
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

  /// Accepts HUM-XXXX-XXXX with or without dashes/spaces, any case.
  /// Non-invite codes (e.g. a university join code) come back compact
  /// (letters/digits only) so they can still be compared.
  static String normalizeCode(String code) {
    final compact = code.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (compact.length == 11 && compact.startsWith('HUM')) {
      return 'HUM-${compact.substring(3, 7)}-${compact.substring(7)}';
    }
    return compact;
  }

  static String compactCode(String code) =>
      code.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  static bool isWellFormedInviteCode(String code) {
    final compact = compactCode(code);
    return compact.length == 11 && compact.startsWith('HUM');
  }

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

  /// Global on-device invite store, keyed by code, shared by demo
  /// office, guest redemption and signed-in redemption on this device
  /// (never scoped to a workspace). Also scans any legacy invite keys
  /// so codes created by older builds are still found.
  Future<List<InviteCode>> localInvites() async {
    final prefs = await _store;
    final byCode = <String, InviteCode>{};
    void addAll(Object? raw) {
      try {
        final decoded = raw is String ? jsonDecode(raw) : raw;
        final list = decoded is List
            ? decoded
            : decoded is Map
                ? decoded.values.toList()
                : const [];
        for (final e in list) {
          if (e is Map) {
            final invite = InviteCode.fromJson(Map<String, dynamic>.from(e));
            byCode.putIfAbsent(compactCode(invite.code), () => invite);
          }
        }
      } catch (_) {
        // Ignore corrupt legacy entries.
      }
    }

    addAll(prefs.getString(_localKey));
    for (final key in prefs.getKeys()) {
      if (key == _localKey || !key.toLowerCase().contains('invite')) {
        continue;
      }
      addAll(prefs.get(key));
    }
    return byCode.values.toList();
  }

  Future<InviteCode?> findLocal(String code) async {
    final compact = compactCode(code);
    final invites = await localInvites();
    return invites.where((i) => compactCode(i.code) == compact).firstOrNull;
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

  /// Creates an invite in the global on-device store. When signed in
  /// it also writes Firestore `invites/{code}` (demo codes keep their
  /// demo flag) so redemption works after sign-in / on another device.
  Future<InviteCode> createInvite({
    required UserRole role,
    required String identifier,
    required bool demo,
    int expiryDays = InviteCode.validDays,
  }) async {
    final now = DateTime.now();
    final invite = InviteCode(
      code: generateCode(),
      role: role,
      identifier: identifier.trim(),
      createdAt: now,
      expiresAt: now.add(Duration(days: expiryDays)),
      isDemo: demo,
    );
    final invites = await localInvites();
    invites.insert(0, invite);
    await _saveLocal(invites);
    if (_online) {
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
      for (final i in invites)
        compactCode(i.code) == compactCode(code)
            ? i.copyWith(revoked: true)
            : i,
    ]);
    if (_online) {
      try {
        await FirebaseFirestore.instance.collection('invites').doc(code).set(
            {'revoked': true},
            SetOptions(merge: true)).timeout(const Duration(seconds: 8));
      } catch (_) {}
    }
  }

  Future<void> _markUsedLocal(InviteCode invite, String redeemedBy) async {
    final invites = await localInvites();
    final compact = compactCode(invite.code);
    var found = false;
    final updated = <InviteCode>[];
    for (final i in invites) {
      if (compactCode(i.code) == compact) {
        found = true;
        updated.add(
            i.copyWith(redeemedBy: redeemedBy, redeemedAt: DateTime.now()));
      } else {
        updated.add(i);
      }
    }
    if (!found) {
      updated.insert(0,
          invite.copyWith(redeemedBy: redeemedBy, redeemedAt: DateTime.now()));
    }
    await _saveLocal(updated);
  }

  Future<void> _syncRedeemed(
      InviteCode invite, String uid, String? email, String normalized) async {
    if (!_online) return;
    try {
      final batch = FirebaseFirestore.instance.batch();
      batch.set(
          FirebaseFirestore.instance.collection('invites').doc(normalized),
          {
            ...invite.toJson(),
            'redeemedBy': uid,
            'redeemedAt': DateTime.now().toIso8601String(),
          },
          SetOptions(merge: true));
      batch.set(FirebaseFirestore.instance.collection('users').doc(uid), {
        'role': invite.role.name,
        'identifier': invite.identifier,
        'email': email,
        'verifiedAt': DateTime.now().toIso8601String(),
        'inviteCode': normalized,
        'demo': invite.isDemo,
      });
      await batch.commit().timeout(const Duration(seconds: 8));
    } catch (_) {
      // Local redemption already succeeded; sync retries next sign-in.
    }
  }

  /// Redeems a demo invite locally. Demo redemption never grants real
  /// access; it only previews that role with sample data.
  Future<RedeemResult> redeemDemo(String code, String identifier) async {
    if (!isWellFormedInviteCode(code)) {
      return const RedeemResult(error: RedeemError.badFormat);
    }
    final invite = await findLocal(code);
    final error = checkRedeemable(invite, identifier: identifier);
    if (error != null) return RedeemResult(error: error);
    await _markUsedLocal(invite!, 'demo');
    return RedeemResult(
        role: invite.role, identifier: invite.identifier, isDemo: true);
  }

  /// Redeems a code for the signed-in user.
  ///
  /// Lookup order: (1) global on-device store — a code the Admin
  /// created in demo on this device redeems here after Google
  /// sign-in, opening that role as a labelled demo preview;
  /// (2) Firestore `invites/{code}` when signed in; (3) the university
  /// join code from setup, only for the workspace owner email, which
  /// opens Transport Office as first admin.
  Future<RedeemResult> redeemForCurrentUser(String code, String identifier,
      {String? email}) async {
    final userEmail = email ??
        (FirebaseConfig.isInitialised
            ? FirebaseAuth.instance.currentUser?.email
            : null);
    final uid = FirebaseConfig.isInitialised
        ? FirebaseAuth.instance.currentUser?.uid
        : null;

    // University join code (e.g. RIPHAH-EUXE from setup wizard).
    final workspace = await WorkspaceService(prefs: _prefs).workspace();
    if (workspace != null &&
        compactCode(code) == compactCode(workspace.joinCode)) {
      final owner = workspace.ownerEmail.trim().toLowerCase();
      final matches = owner.isNotEmpty &&
          (owner == identifier.trim().toLowerCase() ||
              owner == (userEmail ?? '').trim().toLowerCase());
      if (!matches) return const RedeemResult(error: RedeemError.mismatch);
      final invite = InviteCode(
        code: normalizeCode(code),
        role: UserRole.office,
        identifier: workspace.ownerEmail,
        createdAt: DateTime.now(),
        expiresAt: DateTime.now().add(const Duration(days: 3650)),
      );
      if (uid != null) {
        await _syncRedeemed(invite, uid, userEmail, workspace.joinCode);
      }
      return RedeemResult(
          role: UserRole.office,
          identifier: workspace.ownerEmail,
          workspaceId: workspace.universityId);
    }

    if (!isWellFormedInviteCode(code)) {
      return const RedeemResult(error: RedeemError.badFormat);
    }
    final normalized = normalizeCode(code);

    // 1) On-device global store (demo-created codes included).
    var invite = await findLocal(code);
    // 2) Firestore when signed in and not on this device.
    if (invite == null && _online) {
      try {
        final snap = await FirebaseFirestore.instance
            .collection('invites')
            .doc(normalized)
            .get()
            .timeout(const Duration(seconds: 8));
        if (snap.exists) {
          invite = InviteCode.fromJson(
              <String, dynamic>{'code': normalized, ...?snap.data()});
        }
      } catch (_) {
        return const RedeemResult(error: RedeemError.offline);
      }
    }
    if (invite != null && invite.isDemo) {
      return const RedeemResult(error: RedeemError.notFound);
    }
    final error =
        checkRedeemable(invite, identifier: identifier, email: userEmail);
    if (error != null) return RedeemResult(error: error);
    await _markUsedLocal(invite!, uid ?? userEmail ?? 'signed-in');
    if (uid != null) await _syncRedeemed(invite, uid, userEmail, normalized);
    return RedeemResult(
        role: invite.role,
        identifier: invite.identifier,
        isDemo: invite.isDemo);
  }

  /// Regenerates a code: revokes the old one, issues a fresh code for
  /// the same role/identifier. Admin only (enforced in the Admin UI).
  Future<InviteCode> regenerateInvite(InviteCode old,
      {int expiryDays = InviteCode.validDays}) async {
    await revokeInvite(old.code);
    return createInvite(
        role: old.role,
        identifier: old.identifier,
        demo: old.isDemo,
        expiryDays: expiryDays);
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
      if (data?['demo'] == true) return null;
      final role = UserRole.fromName(data?['role'] as String?);
      if (role == null) return null;
      return (role: role, identifier: data?['identifier'] as String? ?? '');
    } catch (_) {
      return null;
    }
  }
}
