import 'dart:convert';
import 'dart:js_interop';

import 'google_sign_in_decision.dart';

/// Web signal gathering for [preferGoogleRedirect]. The signals
/// come from the `humrahBrowserSignals` helper in web/index.html
/// (standalone display mode / iOS navigator.standalone, user
/// agent, coarse pointer, screen width), the same bridge pattern
/// as the install prompt.
@JS('humrahBrowserSignals')
external String _browserSignals();

/// True on mobile web and in the installed PWA, where the Google
/// popup runs in a separate tab/context and Firebase reports
/// popup-closed-by-user after the user picks an account. Those
/// contexts must redirect first; desktop web keeps the popup.
bool googleSignInPrefersRedirect() {
  try {
    final signals = jsonDecode(_browserSignals()) as Map<String, dynamic>;
    return preferGoogleRedirect(
      standalone: signals['standalone'] == true,
      userAgent: signals['userAgent']?.toString() ?? '',
      coarsePointer: signals['coarsePointer'] == true,
      screenWidth: (signals['screenWidth'] as num?)?.toDouble() ?? 0,
    );
  } catch (_) {
    // If the signals cannot be read, keep the desktop behaviour:
    // popup first, with the existing redirect fallback on failure.
    return false;
  }
}
