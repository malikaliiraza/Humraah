import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/firebase_config.dart';

/// Who is using Humrah. The role decides which tools are emphasised;
/// every tool stays reachable for the university demo.
enum UserRole {
  student,
  parent,
  driver,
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

  /// Signed in or guest, role not chosen yet.
  chooseRole,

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
    String? displayName,
    String? email,
    String? photoUrl,
    SharedPreferences? prefs,
  })  : _stage = stage,
        _role = role,
        _isGuest = isGuest,
        _displayName = displayName,
        _email = email,
        _photoUrl = photoUrl,
        _prefs = prefs;

  /// A ready-made guest session, for tests and previews.
  factory AuthService.demo({UserRole role = UserRole.student}) {
    return AuthService(stage: AuthStage.ready, role: role, isGuest: true);
  }

  static const String guestKey = 'humrah_guest_v1';
  static const String roleKey = 'humrah_role_v1';

  AuthStage _stage;
  UserRole? _role;
  bool _isGuest;
  String? _displayName;
  String? _email;
  String? _photoUrl;
  bool _busy = false;
  final SharedPreferences? _prefs;

  AuthStage get stage => _stage;
  UserRole? get role => _role;
  bool get isGuest => _isGuest;
  bool get isSignedIn => !_isGuest && _email != null;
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
      return AuthService(
        stage: role == null ? AuthStage.chooseRole : AuthStage.ready,
        role: role,
        displayName: user.displayName,
        email: user.email,
        photoUrl: user.photoURL,
        prefs: prefs,
      );
    }
    if (guest) {
      return AuthService(
        stage: role == null ? AuthStage.chooseRole : AuthStage.ready,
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
      _stage = _role == null ? AuthStage.chooseRole : AuthStage.ready;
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
    _displayName = null;
    _email = null;
    _photoUrl = null;
    await _prefs?.setBool(guestKey, true);
    _stage = _role == null ? AuthStage.chooseRole : AuthStage.ready;
    notifyListeners();
  }

  Future<void> chooseRole(UserRole role) async {
    _role = role;
    await _prefs?.setString(roleKey, role.name);
    _stage = AuthStage.ready;
    notifyListeners();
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
    _displayName = null;
    _email = null;
    _photoUrl = null;
    await _prefs?.setBool(guestKey, false);
    _stage = AuthStage.signedOut;
    notifyListeners();
  }
}
