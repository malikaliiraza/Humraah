// Whether Google sign-in should redirect instead of using a popup
// in this browser (mobile web and the installed PWA; see
// google_sign_in_decision.dart for the criteria and the reason).
//
// On web this reads the browser signals; everywhere else it
// reports false because native builds do not use the web popup
// flow at all.
export 'google_sign_in_mode_stub.dart'
    if (dart.library.js_interop) 'google_sign_in_mode_web.dart';
