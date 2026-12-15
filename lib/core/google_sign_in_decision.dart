/// Pure decision: should Google sign-in use a full-page redirect
/// instead of a popup in this browser?
///
/// Why this exists (v0.14.5): on phones and in the installed PWA,
/// Firebase's signInWithPopup opens the Google account chooser in a
/// separate Chrome tab/context. The user picks their account, the
/// chooser closes, and Firebase reports `popup-closed-by-user` even
/// though nobody cancelled, so sign-in "restarts" back to the
/// sign-in page with a false cancelled message. A redirect keeps
/// sign-in in the same context and getRedirectResult() completes
/// it on return, so mobile and standalone contexts redirect FIRST.
///
/// Criteria, any one is enough:
/// - standalone display mode / iOS home-screen app: an installed
///   PWA has no real popup window at all.
/// - a mobile user agent (Android, iPhone, iPad, iPod, generic
///   Mobile, Windows Phone, webOS, BlackBerry, Opera Mini).
/// - coarse pointer (touch) on a small screen, which also catches
///   iPadOS reporting a desktop user agent and phones in desktop
///   mode. A large touchscreen laptop keeps the popup.
///
/// Kept free of browser APIs so it is unit-testable; the web
/// implementation in google_sign_in_mode_web.dart only gathers the
/// four signals and calls this.
bool preferGoogleRedirect({
  required bool standalone,
  required String userAgent,
  required bool coarsePointer,
  required double screenWidth,
}) {
  if (standalone) return true;
  if (_mobileUserAgent.hasMatch(userAgent)) return true;
  if (coarsePointer && screenWidth > 0 && screenWidth <= 820) return true;
  return false;
}

final RegExp _mobileUserAgent = RegExp(
  r'Android|iPhone|iPad|iPod|Mobile|Windows Phone|webOS|BlackBerry|'
  r'Opera Mini|IEMobile',
  caseSensitive: false,
);
