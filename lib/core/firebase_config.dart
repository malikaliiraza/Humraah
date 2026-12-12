import 'package:firebase_core/firebase_core.dart';

/// Firebase web configuration for Humrah (ہمراہ).
///
/// Real public web config for Firebase project `humrah-pk` (live at
/// https://humrah-pk.web.app), injected 2026-12-12. These are public
/// client identifiers, not secrets. Google sign-in is enabled and
/// Firestore `live_buses` rules are published (public read,
/// authenticated write). If initialisation ever fails or the device is
/// offline, guest/demo mode still works fully.
class FirebaseConfig {
  FirebaseConfig._();

  static const String apiKey = 'AIzaSyAUMzINdAdFxe3xXGWWD0DvtjG7ESy1fY0';
  static const String authDomain = 'humrah-pk.firebaseapp.com';
  static const String projectId = 'humrah-pk';
  static const String storageBucket = 'humrah-pk.firebasestorage.app';
  static const String messagingSenderId = '580215703044';
  static const String appId = '1:580215703044:web:829a3e1c0f49a0d75f9751';

  static bool get isConfigured =>
      apiKey.isNotEmpty &&
      authDomain.isNotEmpty &&
      projectId.isNotEmpty &&
      appId.isNotEmpty;

  static FirebaseOptions get options => const FirebaseOptions(
        apiKey: apiKey,
        authDomain: authDomain,
        projectId: projectId,
        storageBucket: storageBucket,
        messagingSenderId: messagingSenderId,
        appId: appId,
      );

  /// Initialises Firebase when configured. Never throws: a bad config or
  /// no network must not block the guest/demo path.
  static Future<bool> initialise() async {
    if (!isConfigured) return false;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: options);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static bool get isInitialised {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}
