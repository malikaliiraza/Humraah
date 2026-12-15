import 'package:flutter_test/flutter_test.dart';
import 'package:saferide_campus/core/google_sign_in_decision.dart';
import 'package:saferide_campus/features/auth/auth_service.dart';

// v0.14.5: Google sign-in on mobile web / installed PWA must use a
// redirect first. The popup there runs in a separate tab/context
// and Firebase reports popup-closed-by-user after the user picks
// their account, which looked like a cancel and restarted sign-in.
void main() {
  group('preferGoogleRedirect decision', () {
    const desktopUa = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
        'AppleWebKit/537.36 (KHTML, like Gecko) '
        'Chrome/131.0.0.0 Safari/537.36';
    const androidUa = 'Mozilla/5.0 (Linux; Android 14; SM-A315F) '
        'AppleWebKit/537.36 (KHTML, like Gecko) '
        'Chrome/131.0.0.0 Mobile Safari/537.36';
    const iphoneUa = 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like '
        'Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) '
        'Version/17.0 Mobile/15E148 Safari/604.1';

    test('desktop browser keeps the popup', () {
      expect(
        preferGoogleRedirect(
          standalone: false,
          userAgent: desktopUa,
          coarsePointer: false,
          screenWidth: 1920,
        ),
        isFalse,
      );
    });

    test('large touchscreen laptop keeps the popup', () {
      expect(
        preferGoogleRedirect(
          standalone: false,
          userAgent: desktopUa,
          coarsePointer: true,
          screenWidth: 1920,
        ),
        isFalse,
      );
    });

    test('installed PWA (standalone) redirects first', () {
      expect(
        preferGoogleRedirect(
          standalone: true,
          userAgent: desktopUa,
          coarsePointer: false,
          screenWidth: 1920,
        ),
        isTrue,
      );
    });

    test('Android phone browser redirects first', () {
      expect(
        preferGoogleRedirect(
          standalone: false,
          userAgent: androidUa,
          coarsePointer: true,
          screenWidth: 360,
        ),
        isTrue,
      );
    });

    test('iPhone Safari redirects first', () {
      expect(
        preferGoogleRedirect(
          standalone: false,
          userAgent: iphoneUa,
          coarsePointer: true,
          screenWidth: 390,
        ),
        isTrue,
      );
    });

    test('small touch screen redirects even with a desktop user agent', () {
      // iPadOS desktop UA, or a phone in desktop mode.
      expect(
        preferGoogleRedirect(
          standalone: false,
          userAgent: desktopUa,
          coarsePointer: true,
          screenWidth: 768,
        ),
        isTrue,
      );
    });

    test('small non-touch window keeps the popup', () {
      expect(
        preferGoogleRedirect(
          standalone: false,
          userAgent: desktopUa,
          coarsePointer: false,
          screenWidth: 700,
        ),
        isFalse,
      );
    });
  });

  group('popup-closed-by-user handling', () {
    test('desktop cancel does not redirect and maps to cancelled', () {
      expect(AuthService.shouldFallbackToRedirect('popup-closed-by-user'),
          isFalse);
      expect(
        AuthService.shouldFallbackToRedirect('auth/popup-closed-by-user',
            popupUnreliable: false),
        isFalse,
      );
      expect(AuthService.kindForCode('popup-closed-by-user'),
          AuthErrorKind.cancelled);
    });

    test('mobile/standalone popup-closed falls back to redirect once', () {
      // The environment closed the popup after account selection;
      // the user must not be told they cancelled.
      expect(
        AuthService.shouldFallbackToRedirect('popup-closed-by-user',
            popupUnreliable: true),
        isTrue,
      );
      expect(
        AuthService.shouldFallbackToRedirect('auth/popup-closed-by-user',
            popupUnreliable: true),
        isTrue,
      );
    });

    test('popup environment failures still fall back everywhere', () {
      for (final code in [
        'popup-blocked',
        'operation-not-supported-in-this-environment',
        'internal-error',
        'cancelled-popup-request',
        'web-storage-unsupported',
      ]) {
        expect(AuthService.shouldFallbackToRedirect(code), isTrue,
            reason: code);
        expect(
            AuthService.shouldFallbackToRedirect(code, popupUnreliable: true),
            isTrue,
            reason: code);
      }
    });

    test('real auth errors never fall back to redirect', () {
      for (final code in [
        'unauthorized-domain',
        'invalid-credential',
        'network-request-failed',
        'too-many-requests',
        'user-disabled',
      ]) {
        expect(
            AuthService.shouldFallbackToRedirect(code, popupUnreliable: true),
            isFalse,
            reason: code);
      }
    });
  });
}
