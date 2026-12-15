import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/firebase_config.dart';
import '../../core/google_sign_in_mode.dart';
import '../tripsystem/trip_repository.dart';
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
  /// Sign-in page (Google, email and password, or guest).
  signedOut,

  /// Guest demo: choose which role to preview with sample data.
  chooseRole,

  /// Signed in with Google but no verified role record yet: enter the
  /// verification code from the transport office.
  verifyCode,

  /// Inside the app.
  ready,
}

/// Why a sign-in attempt did not complete. The UI maps each kind to a
/// clear English/Urdu message and also shows the raw Firebase error
/// code, so a failure on a real phone is diagnosable instead of a
/// generic "could not be completed".
enum AuthErrorKind {
  cancelled,
  popupFailed,
  unauthorizedDomain,
  invalidCredential,
  userNotFound,
  emailInUse,
  accountExistsDifferent,
  weakPassword,
  invalidEmail,
  network,
  providerDisabled,
  tooManyRequests,
  userDisabled,
  notConfigured,
  unknown,
}

/// Result of a sign-in, account creation or password reset attempt.
/// [redirecting] means the browser is leaving for Google sign-in and
/// the result will arrive through getRedirectResult on return.
class AuthResult {
  const AuthResult._({
    required this.ok,
    this.kind,
    this.code,
    this.redirecting = false,
  });

  const AuthResult.success() : this._(ok: true);

  const AuthResult.failure(AuthErrorKind kind, {String? code})
      : this._(ok: false, kind: kind, code: code);

  const AuthResult.redirecting() : this._(ok: false, redirecting: true);

  final bool ok;
  final AuthErrorKind? kind;

  /// Raw Firebase error code, for display and debug logs.
  final String? code;
  final bool redirecting;
}

/// Session and role state for Humrah.
///
/// Sign-in is real Firebase Auth (Google popup with redirect
/// fallback on web, or email and password) when [FirebaseConfig] is
/// filled in by the deployer. When it is not, or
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
    String? workspaceId,
    String? tripId,
    String? childIdentifier,
    SharedPreferences? prefs,
  })  : _stage = stage,
        _role = role,
        _isGuest = isGuest,
        _isVerified = isVerified,
        _verifiedIdentifier = verifiedIdentifier,
        _displayName = displayName,
        _email = email,
        _photoUrl = photoUrl,
        _workspaceId = workspaceId,
        _tripId = tripId,
        _childIdentifier = childIdentifier,
        _prefs = prefs;

  /// A ready-made verified session, for tests only. There is no
  /// guest/demo entry in the app UI any more (v0.14.0): every real
  /// session is signed in and code-verified.
  factory AuthService.demo({UserRole role = UserRole.student}) {
    return AuthService(
      stage: AuthStage.ready,
      role: role,
      isVerified: true,
      verifiedIdentifier: 'SAMPLE-ID',
      email: 'test@humrah.local',
      displayName: 'Test User',
    );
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
  static const String workspaceIdKey = 'humrah_workspace_id_v1';
  static const String tripIdKey = 'humrah_trip_id_v1';
  static const String childIdKey = 'humrah_child_id_v1';
  static const String cnicKey = 'humrah_cnic_v1';

  AuthStage _stage;
  UserRole? _role;
  UserRole? _pendingRole;
  bool _isGuest;
  bool _isVerified;
  String? _verifiedIdentifier;
  String? _displayName;
  String? _email;
  String? _photoUrl;
  String? _workspaceId;
  String? _tripId;
  String? _childIdentifier;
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

  /// Demo mode was removed in v0.14.0. Kept as a constant false so
  /// older call sites compile; nothing in the UI is demo/sample.
  bool get isDemo => false;
  String? get workspaceId => _workspaceId;
  String? get tripId => _tripId;

  /// For a parent session: the one child's student ID.
  String? get childIdentifier => _childIdentifier;
  String? get verifiedIdentifier => _verifiedIdentifier;

  /// Real (non-sample) actions: issuing real passes, office invites.
  bool get canDoRealOfficeActions =>
      _role == UserRole.office && (isVerified || _workspaceId != null);
  bool get busy => _busy;
  String? get displayName => _displayName;
  String? get email => _email;
  String? get photoUrl => _photoUrl;
  bool get firebaseAvailable =>
      FirebaseConfig.isConfigured && FirebaseConfig.isInitialised;
  bool get googleAvailable => firebaseAvailable;

  /// Firebase error codes where the popup itself cannot work in this
  /// browser (mobile and in-app browsers block or break popups), so
  /// one redirect attempt is the right fallback. A popup the user
  /// deliberately closed on desktop is not in this list.
  static const Set<String> redirectFallbackCodes = {
    'popup-blocked',
    'operation-not-supported-in-this-environment',
    'internal-error',
    'cancelled-popup-request',
    'web-storage-unsupported',
  };

  static String normalizeCode(String code) =>
      code.startsWith('auth/') ? code.substring(5) : code;

  /// Whether a failed Google popup should retry once as a redirect.
  ///
  /// [popupUnreliable] is true on mobile web and in the installed
  /// PWA (see google_sign_in_decision.dart). There the popup runs
  /// in a separate tab/context, so Firebase reports
  /// `popup-closed-by-user` even after the user picked their
  /// account; that is the environment closing it, not a cancel, so
  /// it falls back to redirect instead of falsely telling the user
  /// they cancelled. On desktop a closed popup stays a cancel.
  /// The retry is a single redirect, completed by
  /// getRedirectResult in [load], so it cannot loop.
  static bool shouldFallbackToRedirect(String code,
      {bool popupUnreliable = false}) {
    final normalized = normalizeCode(code);
    if (redirectFallbackCodes.contains(normalized)) return true;
    return popupUnreliable && normalized == 'popup-closed-by-user';
  }

  /// Maps a Firebase Auth error code to the message kind the UI shows.
  static AuthErrorKind kindForCode(String code) {
    return switch (normalizeCode(code)) {
      'popup-closed-by-user' ||
      'cancelled-popup-request' =>
        AuthErrorKind.cancelled,
      'popup-blocked' ||
      'operation-not-supported-in-this-environment' ||
      'web-storage-unsupported' =>
        AuthErrorKind.popupFailed,
      'unauthorized-domain' => AuthErrorKind.unauthorizedDomain,
      'invalid-credential' ||
      'wrong-password' ||
      'invalid-login-credentials' =>
        AuthErrorKind.invalidCredential,
      'user-not-found' => AuthErrorKind.userNotFound,
      'email-already-in-use' => AuthErrorKind.emailInUse,
      'account-exists-with-different-credential' =>
        AuthErrorKind.accountExistsDifferent,
      'weak-password' => AuthErrorKind.weakPassword,
      'invalid-email' => AuthErrorKind.invalidEmail,
      'network-request-failed' => AuthErrorKind.network,
      'operation-not-allowed' => AuthErrorKind.providerDisabled,
      'too-many-requests' => AuthErrorKind.tooManyRequests,
      'user-disabled' => AuthErrorKind.userDisabled,
      _ => AuthErrorKind.unknown,
    };
  }

  /// Loads the persisted guest/role choice and any existing Firebase
  /// session. Safe when Firebase is unconfigured.
  static Future<AuthService> load() async {
    final prefs = await SharedPreferences.getInstance();
    final role = UserRole.fromName(prefs.getString(roleKey));
    final guest = prefs.getBool(guestKey) ?? false;
    User? user;
    if (FirebaseConfig.isInitialised) {
      try {
        // Returning from a Google redirect sign-in: complete it here
        // so the user lands on role selection, or straight inside
        // when a verified record already exists for this email.
        final redirect = await FirebaseAuth.instance.getRedirectResult();
        user = redirect.user ?? FirebaseAuth.instance.currentUser;
      } on FirebaseAuthException catch (e) {
        // No redirect loop: log the code once and fall through to the
        // sign-in page, where Google or email sign-in can be retried.
        debugPrint('Humrah redirect sign-in failed: ${e.code}');
        try {
          user = FirebaseAuth.instance.currentUser;
        } catch (_) {
          user = null;
        }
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
      await service._finishSignIn(user);
      return service;
    }
    // Guest/demo sessions from older versions are not restored:
    // v0.14.0 is real sign-in only.
    if (guest) {
      await prefs.setBool(guestKey, false);
    }
    return AuthService(role: role, prefs: prefs);
  }

  /// Shared post-sign-in path for Google and email accounts: clears
  /// guest mode, restores a verified record for this email when one
  /// exists, otherwise lands on role selection. Selecting a role
  /// still needs the verification code before any portion opens.
  Future<void> _finishSignIn(User user) async {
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
      _workspaceId = local._workspaceId;
      _tripId = local._tripId;
      _childIdentifier = local._childIdentifier;
      _stage = AuthStage.ready;
      return;
    }
    final record = await InviteService(prefs: _prefs).verifiedRecord();
    if (record != null) {
      _role = record.role;
      _isVerified = true;
      _verifiedIdentifier = record.identifier;
      _stage = AuthStage.ready;
      await _persistRecord(demo: false);
    } else {
      _isVerified = false;
      _role = null;
      _pendingRole = null;
      _stage = AuthStage.chooseRole;
    }
  }

  AuthResult _failure(FirebaseAuthException e) {
    debugPrint('Humrah sign-in failed: ${e.code}');
    return AuthResult.failure(kindForCode(e.code), code: e.code);
  }

  /// Real Google sign-in through Firebase Auth.
  ///
  /// Mobile web and the installed PWA redirect FIRST (v0.14.5):
  /// there the popup opens the Google chooser in a separate
  /// tab/context, and after the user picks their account Firebase
  /// reports popup-closed-by-user, so sign-in appeared to restart
  /// with a false "cancelled" message. A redirect stays in the
  /// same context and the return is completed in [load] through
  /// getRedirectResult. Desktop web keeps the popup first, with
  /// one redirect fallback when the popup cannot work in that
  /// browser. A popup the desktop user closed on purpose does not
  /// redirect; it reports a clear cancelled message instead.
  Future<AuthResult> signInWithGoogle() async {
    if (_busy) {
      return const AuthResult.failure(AuthErrorKind.unknown, code: 'busy');
    }
    if (!firebaseAvailable) {
      return const AuthResult.failure(AuthErrorKind.notConfigured,
          code: 'not-configured');
    }
    _busy = true;
    notifyListeners();
    try {
      final provider = GoogleAuthProvider()
        ..addScope('email')
        ..setCustomParameters({'prompt': 'select_account'});
      if (!kIsWeb) {
        final credential =
            await FirebaseAuth.instance.signInWithProvider(provider);
        final user = credential.user;
        if (user == null) {
          return const AuthResult.failure(AuthErrorKind.unknown,
              code: 'no-user');
        }
        await _finishSignIn(user);
        return const AuthResult.success();
      }
      final popupUnreliable = googleSignInPrefersRedirect();
      if (popupUnreliable) {
        debugPrint('Humrah Google sign-in: mobile/standalone, '
            'using redirect first.');
        await FirebaseAuth.instance.signInWithRedirect(provider);
        return const AuthResult.redirecting();
      }
      try {
        final credential =
            await FirebaseAuth.instance.signInWithPopup(provider);
        final user = credential.user;
        if (user == null) {
          return const AuthResult.failure(AuthErrorKind.unknown,
              code: 'no-user');
        }
        await _finishSignIn(user);
        return const AuthResult.success();
      } on FirebaseAuthException catch (e) {
        if (!shouldFallbackToRedirect(e.code,
            popupUnreliable: popupUnreliable)) {
          return _failure(e);
        }
        debugPrint('Humrah Google popup failed (${e.code}); using redirect.');
        await FirebaseAuth.instance.signInWithRedirect(provider);
        return const AuthResult.redirecting();
      }
    } on FirebaseAuthException catch (e) {
      return _failure(e);
    } catch (e) {
      debugPrint('Humrah Google sign-in failed: $e');
      return const AuthResult.failure(AuthErrorKind.unknown, code: 'unknown');
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Email and password sign-in through Firebase Auth. Works on
  /// every browser, including ones where the Google popup cannot.
  Future<AuthResult> signInWithEmail(String email, String password) async {
    if (_busy) {
      return const AuthResult.failure(AuthErrorKind.unknown, code: 'busy');
    }
    if (!firebaseAvailable) {
      return const AuthResult.failure(AuthErrorKind.notConfigured,
          code: 'not-configured');
    }
    _busy = true;
    notifyListeners();
    try {
      final credential = await FirebaseAuth.instance
          .signInWithEmailAndPassword(email: email.trim(), password: password);
      final user = credential.user;
      if (user == null) {
        return const AuthResult.failure(AuthErrorKind.unknown, code: 'no-user');
      }
      await _finishSignIn(user);
      return const AuthResult.success();
    } on FirebaseAuthException catch (e) {
      return _failure(e);
    } catch (e) {
      debugPrint('Humrah email sign-in failed: $e');
      return const AuthResult.failure(AuthErrorKind.unknown, code: 'unknown');
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Creates an email and password account, then follows the same
  /// post-sign-in path as Google: role selection, then the
  /// verification code before any real portion opens.
  Future<AuthResult> createAccountWithEmail(String email, String password,
      {String? displayName, String? cnic}) async {
    if (_busy) {
      return const AuthResult.failure(AuthErrorKind.unknown, code: 'busy');
    }
    if (!firebaseAvailable) {
      return const AuthResult.failure(AuthErrorKind.notConfigured,
          code: 'not-configured');
    }
    _busy = true;
    notifyListeners();
    try {
      final credential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
              email: email.trim(), password: password);
      final user = credential.user;
      if (user == null) {
        return const AuthResult.failure(AuthErrorKind.unknown, code: 'no-user');
      }
      if (displayName != null && displayName.trim().isNotEmpty) {
        try {
          await user.updateDisplayName(displayName.trim());
        } catch (_) {}
      }
      if (cnic != null && cnic.trim().isNotEmpty) {
        await _prefs?.setString(cnicKey, cnic.trim());
      }
      await _finishSignIn(user);
      if (displayName != null && displayName.trim().isNotEmpty) {
        _displayName = displayName.trim();
        notifyListeners();
      }
      return const AuthResult.success();
    } on FirebaseAuthException catch (e) {
      return _failure(e);
    } catch (e) {
      debugPrint('Humrah account creation failed: $e');
      return const AuthResult.failure(AuthErrorKind.unknown, code: 'unknown');
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Sends a password reset email for an email account.
  Future<AuthResult> sendPasswordReset(String email) async {
    if (_busy) {
      return const AuthResult.failure(AuthErrorKind.unknown, code: 'busy');
    }
    if (!firebaseAvailable) {
      return const AuthResult.failure(AuthErrorKind.notConfigured,
          code: 'not-configured');
    }
    _busy = true;
    notifyListeners();
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
      return const AuthResult.success();
    } on FirebaseAuthException catch (e) {
      return _failure(e);
    } catch (e) {
      debugPrint('Humrah password reset failed: $e');
      return const AuthResult.failure(AuthErrorKind.unknown, code: 'unknown');
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Guest entry was removed in v0.14.0. Kept only so old call sites
  /// compile; it never opens anything.
  Future<void> continueAsGuest() async {
    _stage = AuthStage.signedOut;
    notifyListeners();
  }

  /// Role tapped after sign-in/guest entry. A signed-in unverified user tapping a
  /// role stays locked on the verification screen, and a verified
  /// role cannot be switched by tapping — that needs a new invite.
  Future<void> chooseRole(UserRole role) async {
    if (_isVerified) return; // verified role needs a new invite to change
    if (isSignedIn) {
      // Real portion opens only after the verification code.
      _pendingRole = role;
      _stage = AuthStage.verifyCode;
      notifyListeners();
    }
  }

  /// Change role / enter another code from inside a portion (e.g. an
  /// admin testing a student or teacher code). Keeps the sign-in,
  /// clears the current portion, returns to role selection. The old
  /// portion can be reopened by entering its code again.
  Future<void> enterAnotherCode() async {
    _isVerified = false;
    _verifiedIdentifier = null;
    _role = null;
    _pendingRole = null;
    _workspaceId = null;
    _tripId = null;
    _childIdentifier = null;
    _stage = AuthStage.chooseRole;
    notifyListeners();
    await _prefs?.remove(verifiedRoleKey);
    await _prefs?.remove(verifiedIdKey);
    await _prefs?.remove(verifiedDemoKey);
    await _prefs?.remove(verifiedEmailKey);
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
    await _prefs?.setString(workspaceIdKey, _workspaceId ?? '');
    await _prefs?.setString(tripIdKey, _tripId ?? '');
    await _prefs?.setString(childIdKey, _childIdentifier ?? '');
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
    if (demo) return null; // old demo records never open real access
    String? orNull(String? v) => (v == null || v.isEmpty) ? null : v;
    return AuthService(
      stage: AuthStage.ready,
      role: role,
      isVerified: true,
      verifiedIdentifier: store.getString(verifiedIdKey),
      email: email,
      workspaceId: orNull(store.getString(workspaceIdKey)),
      tripId: orNull(store.getString(tripIdKey)),
      childIdentifier: orNull(store.getString(childIdKey)),
      prefs: store,
    );
  }

  Future<RedeemResult> redeemInvite(String code, String identifier) async {
    if (!isSignedIn) {
      return const RedeemResult(error: RedeemError.offline);
    }
    // 1) Trip assignment code: opens only that trip, only that role.
    final tripResult = await TripRepository(prefs: _prefs)
        .redeemCode(code, identifier, email: _email);
    if (tripResult.ok) {
      _role = tripResult.role;
      _isVerified = true;
      _verifiedIdentifier = tripResult.identifier;
      _workspaceId = tripResult.workspaceId;
      _tripId = tripResult.tripId;
      _childIdentifier = tripResult.childIdentifier;
      _stage = AuthStage.ready;
      await _persistRecord(demo: false);
      notifyListeners();
      return tripResult;
    }
    // 2) Workspace invite / owner join code.
    final result = await InviteService(prefs: _prefs)
        .redeemForCurrentUser(code, identifier, email: _email);
    if (result.ok && !result.isDemo) {
      _role = result.role;
      _isVerified = true;
      _verifiedIdentifier = result.identifier;
      _workspaceId = result.workspaceId ?? _workspaceId;
      _tripId = null;
      _childIdentifier = null;
      _stage = AuthStage.ready;
      await _persistRecord(demo: false);
      notifyListeners();
      return result;
    }
    if (result.ok) {
      return const RedeemResult(error: RedeemError.notFound);
    }
    // A trip code's own verdict is authoritative: wrong identifier,
    // revoked, already used by someone else, or an inactive trip.
    if (tripResult.error == RedeemError.mismatch ||
        tripResult.error == RedeemError.revoked ||
        tripResult.error == RedeemError.alreadyUsed ||
        tripResult.error == RedeemError.expired) {
      return tripResult;
    }
    // The trip-code check could not reach Firestore, so the code
    // may still exist on Admin's device: report offline (retry
    // online) instead of masking it as a bad-format invite code,
    // unless the invite check itself found a definite verdict.
    if (tripResult.error == RedeemError.offline &&
        result.error != RedeemError.mismatch &&
        result.error != RedeemError.revoked) {
      return tripResult;
    }
    return result;
  }

  /// Old demo code entry, removed from the UI in v0.14.0.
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

  /// First admin after creating a workspace: office portion opens,
  /// scoped to that workspace.
  Future<void> becomeWorkspaceAdmin(String workspaceId) async {
    _role = UserRole.office;
    _isVerified = isSignedIn;
    _verifiedIdentifier = _email;
    _workspaceId = workspaceId;
    _tripId = null;
    _childIdentifier = null;
    _stage = AuthStage.ready;
    await _persistRecord(demo: false);
    notifyListeners();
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
    _workspaceId = null;
    _tripId = null;
    _childIdentifier = null;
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
