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
      final record = await InviteService(prefs: prefs).verifiedRecord();
      if (record != null) {
        service._role = record.role;
        service._isVerified = true;
        service._verifiedIdentifier = record.identifier;
        service._stage = AuthStage.ready;
      }
      return service;
    }
    if (guest) {
      // Roles always come after sign-in/guest entry, even on relaunch.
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
    await _prefs?.setBool(guestKey, true);
    _stage = AuthStage.chooseRole;
    notifyListeners();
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
    if (isSignedIn && !_isVerified) {
      _stage = AuthStage.chooseRole;
      notifyListeners();
    }
  }

  /// Redeems a transport-office verification code for the signed-in
  /// user. On success that role portion opens; on failure the app
  /// stays locked and the error is returned for display.
  Future<RedeemResult> redeemInvite(String code, String identifier) async {
    if (!isSignedIn) {
      return const RedeemResult(error: RedeemError.offline);
    }
    final result = await InviteService(prefs: _prefs)
        .redeemForCurrentUser(code, identifier);
    if (result.ok) {
      _role = result.role;
      _isVerified = true;
      _verifiedIdentifier = result.identifier;
      _stage = AuthStage.ready;
      notifyListeners();
    }
    return result;
  }

  Future<void> signOut() async {
    if (FirebaseConfig.isInitialised) {
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {
        // Local sign-out below still applies.
      }
    }
    _isGuest = false;
    _isVerified = false;
    _verifiedIdentifier = null;
    _role = null;
    _displayName = null;
    _email = null;
    _photoUrl = null;
    await _prefs?.setBool(guestKey, false);
    _stage = AuthStage.signedOut;
    notifyListeners();
  }
}
