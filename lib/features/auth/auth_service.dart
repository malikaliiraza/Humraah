import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/firebase_config.dart';
import 'invite_service.dart';

/// Who is using Humrah. Selecting a role never opens that portion:
/// real access needs Google sign-in plus a verification invite code
/// from the transport office. Guest/demo previews sample data only.
enum UserRole {
  student,
  parent,
  driver,
  teacher,
  office;

  static UserRole? fromName(String? name) {
    for (final role in UserRole.values) {
      if (role.name == name) return role;
    }
    return null;
  }
}

enum AuthStage {
  /// Sign-in page (Google or guest).
  signedOut,

  /// Guest demo: choose which role to preview with sample data.
  chooseRole,

  /// Signed in with Google but no verified role record yet: enter the
  /// verification code from the transport office.
  verifyCode,

  /// Inside the app.
  ready,
}

/// Session and role state for Humrah.
///
/// Google sign-in is real Firebase Auth (popup on web) when
/// [FirebaseConfig] is filled in by the deployer. When it is not, or
/// the device is offline, the guest path always works and nothing
/// blocks or crashes. Guest choice and role persist locally; a Google
/// session persists through Firebase itself.
class AuthService extends ChangeNotifier {
  AuthService({
    AuthStage stage = AuthStage.signedOut,
    UserRole? role,
    bool isGuest = false,
    bool isVerified = false,
    String? verifiedIdentifier,
    String? displayName,
    String? email,
    String? photoUrl,
    SharedPreferences? prefs,
  })  : _stage = stage,
        _role = role,
        _isGuest = isGuest,
        _isVerified = isVerified,
        _verifiedIdentifier = verifiedIdentifier,
        _displayName = displayName,
        _email = email,
        _photoUrl = photoUrl,
        _prefs = prefs;

  /// A ready-made guest session, for tests and previews.
  factory AuthService.demo({UserRole role = UserRole.student}) {
    return AuthService(stage: AuthStage.ready, role: role, isGuest: true);
  }

  /// A verified session, for tests.
  factory AuthService.verified({
    UserRole role = UserRole.student,
    String identifier = 'F24-BSSE-0068',
  }) {
    return AuthService(
      stage: AuthStage.ready,
      role: role,
      isVerified: true,
      verifiedIdentifier: identifier,
      email: 'student@example.com',
      displayName: 'Verified User',
    );
  }

  static const String guestKey = 'humrah_guest_v1';
  static const String roleKey = 'humrah_role_v1';
  static const String verifiedRoleKey = 'humrah_verified_role_v1';
  static const String verifiedIdKey = 'humrah_verified_id_v1';
  static const String verifiedDemoKey = 'humrah_verified_demo_v1';
  static const String verifiedEmailKey = 'humrah_verified_email_v1';

  AuthStage _stage;
  UserRole? _role;
  UserRole? _pendingRole;
  bool _isGuest;
  bool _isVerified;
  String? _verifiedIdentifier;
  String? _displayName;
  String? _email;
  String? _photoUrl;
  bool _busy = false;
  final SharedPreferences? _prefs;

  AuthStage get stage => _stage;
  UserRole? get role => _role;
  UserRole? get pendingRole => _pendingRole;
  bool get isGuest => _isGuest;
  bool get isSignedIn => !_isGuest && _email != null;

  /// True only after Google sign-in + invite redemption (or an existing
  /// verified role record). Demo/guest is never verified.
  bool get isVerified => _isVerified && isSignedIn;
  bool get isDemo => !isVerified;
  String? get verifiedIdentifier => _verifiedIdentifier;

  /// Real (non-sample) actions: issuing real passes, office invites.
  bool get canDoRealOfficeActions => isVerified && _role == UserRole.office;
  bool get busy => _busy;
  String? get displayName => _displayName;
  String? get email => _email;
  String? get photoUrl => _photoUrl;
  bool get googleAvailable =>
      FirebaseConfig.isConfigured && FirebaseConfig.isInitialised;

  /// Loads the persisted guest/role choice and any existing Firebase
  /// session. Safe when Firebase is unconfigured.
  static Future<AuthService> load() async {
    final prefs = await SharedPreferences.getInstance();
    final role = UserRole.fromName(prefs.getString(roleKey));
    final guest = prefs.getBool(guestKey) ?? false;
    User? user;
    if (FirebaseConfig.isInitialised) {
      try {
        user = FirebaseAuth.instance.currentUser;
      } catch (_) {
        user = null;
      }
    }
    if (user != null) {
      final service = AuthService(
        stage: AuthStage.chooseRole,
        displayName: user.displayName,
        email: user.email,
        photoUrl: user.photoURL,
        prefs: prefs,
      );
      final local = await restoreForEmail(user.email ?? '', prefs: prefs);
      if (local != null) {
        service._role = local._role;
        service._isVerified = local._isVerified;
        service._verifiedIdentifier = local._verifiedIdentifier;
        service._stage = AuthStage.ready;
        return service;
      }
      final record = await InviteService(prefs: prefs).verifiedRecord();
      if (record != null) {
        service._role = record.role;
        service._isVerified = true;
        service._verifiedIdentifier = record.identifier;
        service._stage = AuthStage.ready;
        await service._persistRecord(demo: false);
      }
      return service;
    }
    if (guest) {
      // A redeemed demo code reopens its labelled demo portion on
      // reload; otherwise roles come after guest entry.
      final demoRole = UserRole.fromName(prefs.getString(verifiedRoleKey));
      if (demoRole != null && (prefs.getBool(verifiedDemoKey) ?? false)) {
        return AuthService(
          stage: AuthStage.ready,
          role: demoRole,
          isGuest: true,
          verifiedIdentifier: prefs.getString(verifiedIdKey),
          prefs: prefs,
        );
      }
      return AuthService(
        stage: AuthStage.chooseRole,
        role: role,
        isGuest: true,
        prefs: prefs,
      );
    }
    return AuthService(role: role, prefs: prefs);
  }

  /// Real Google sign-in through Firebase Auth. Returns false (without
  /// throwing) when unconfigured, cancelled, or offline, so the UI can
  /// show a plain message and offer guest mode.
  Future<bool> signInWithGoogle() async {
    if (!googleAvailable || _busy) return false;
    _busy = true;
    notifyListeners();
    try {
      final provider = GoogleAuthProvider()
        ..addScope('email')
        ..setCustomParameters({'prompt': 'select_account'});
      final credential = kIsWeb
          ? await FirebaseAuth.instance.signInWithPopup(provider)
          : await FirebaseAuth.instance.signInWithProvider(provider);
      final user = credential.user;
      if (user == null) return false;
      _isGuest = false;
      _displayName = user.displayName;
      _email = user.email;
      _photoUrl = user.photoURL;
      await _prefs?.setBool(guestKey, false);
      final local = await restoreForEmail(_email ?? '', prefs: _prefs);
      if (local != null) {
        _role = local._role;
        _isVerified = local._isVerified;
        _verifiedIdentifier = local._verifiedIdentifier;
        _stage = AuthStage.ready;
        return true;
      }
      final record = await InviteService(prefs: _prefs).verifiedRecord();
      if (record != null) {
        _role = record.role;
        _isVerified = true;
        _verifiedIdentifier = record.identifier;
        _stage = AuthStage.ready;
      } else {
        _isVerified = false;
        _role = null;
        _pendingRole = null;
        _stage = AuthStage.chooseRole;
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> continueAsGuest() async {
    _isGuest = true;
    _isVerified = false;
    _verifiedIdentifier = null;
    _displayName = null;
    _email = null;
    _photoUrl = null;
    _stage = AuthStage.chooseRole;
    notifyListeners();
    await _prefs?.setBool(guestKey, true);
  }

  /// Role tapped after sign-in/guest entry. A signed-in unverified user tapping a
  /// role stays locked on the verification screen, and a verified
  /// role cannot be switched by tapping — that needs a new invite.
  Future<void> chooseRole(UserRole role) async {
    if (_isGuest) {
      // Demo preview of that role, sample data only.
      _role = role;
      _pendingRole = null;
      await _prefs?.setString(roleKey, role.name);
      _stage = AuthStage.ready;
      notifyListeners();
      return;
    }
    if (_isVerified) return; // verified role needs a new invite to change
    if (isSignedIn) {
      // Real portion opens only after the verification code.
      _pendingRole = role;
      _stage = AuthStage.verifyCode;
      notifyListeners();
    }
  }

  /// Back from verification to role selection.
  void backToRoles() {
    if (_isVerified) return;
    _pendingRole = null;
    _stage = AuthStage.chooseRole;
    notifyListeners();
  }

  /// Redeems a transport-office verification code for the signed-in
  /// user. On success that role portion opens; on failure the app
  /// stays locked and the error is returned for display.
  Future<void> _persistRecord({required bool demo}) async {
    if (_role == null) return;
    await _prefs?.setString(verifiedRoleKey, _role!.name);
    await _prefs?.setString(verifiedIdKey, _verifiedIdentifier ?? '');
    await _prefs?.setBool(verifiedDemoKey, demo);
    await _prefs?.setString(verifiedEmailKey, _email ?? '');
    await _prefs?.setString(roleKey, _role!.name);
  }

  /// Restores a persisted redeemed record for [email] (reload path).
  /// Demo records restore as labelled demo preview, never verified.
  static Future<AuthService?> restoreForEmail(String email,
      {SharedPreferences? prefs}) async {
    final store = prefs ?? await SharedPreferences.getInstance();
    final role = UserRole.fromName(store.getString(verifiedRoleKey));
    if (role == null) return null;
    final savedEmail = store.getString(verifiedEmailKey) ?? '';
    if (savedEmail.toLowerCase() != email.trim().toLowerCase()) return null;
    final demo = store.getBool(verifiedDemoKey) ?? false;
    return AuthService(
      stage: AuthStage.ready,
      role: role,
      isVerified: !demo,
      verifiedIdentifier: store.getString(verifiedIdKey),
      email: email,
      prefs: store,
    );
  }

  Future<RedeemResult> redeemInvite(String code, String identifier) async {
    if (!isSignedIn) {
      // No Google session: redeem locally as demo preview instead of
      // a misleading connection error. Guest flow has no Firestore
      // dependency.
      return redeemDemoInvite(code, identifier);
    }
    final result = await InviteService(prefs: _prefs)
        .redeemForCurrentUser(code, identifier, email: _email);
    if (result.ok) {
      _role = result.role;
      // A demo-office code opens a labelled demo preview only.
      _isVerified = !result.isDemo;
      _verifiedIdentifier = result.identifier;
      _stage = AuthStage.ready;
      await _persistRecord(demo: result.isDemo);
      notifyListeners();
    }
    return result;
  }

  /// Guest/demo code entry: opens that role as sample-data preview.
  Future<RedeemResult> redeemDemoInvite(String code, String identifier) async {
    final result =
        await InviteService(prefs: _prefs).redeemDemo(code, identifier);
    if (result.ok) {
      _role = result.role;
      _isVerified = false;
      _verifiedIdentifier = result.identifier;
      _stage = AuthStage.ready;
      await _prefs?.setBool(guestKey, true);
      await _persistRecord(demo: true);
      notifyListeners();
    }
    return result;
  }

  Future<void> signOut() async {
    // Navigate immediately; Firebase/prefs cleanup must never trap
    // the user on this screen.
    _isGuest = false;
    _isVerified = false;
    _verifiedIdentifier = null;
    _role = null;
    _pendingRole = null;
    _displayName = null;
    _email = null;
    _photoUrl = null;
    _stage = AuthStage.signedOut;
    notifyListeners();
    if (FirebaseConfig.isInitialised) {
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
    }
    await _prefs?.setBool(guestKey, false);
    await _prefs?.remove(verifiedRoleKey);
    await _prefs?.remove(verifiedIdKey);
    await _prefs?.remove(verifiedDemoKey);
    await _prefs?.remove(verifiedEmailKey);
  }
}
