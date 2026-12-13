import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/firebase_config.dart';
import '../models/bus_pass.dart';

/// Best-effort Firestore sync for office-issued passes.
///
/// When the office is signed in with Google, the issued pass is written
/// to `passes/{passId}` so a conductor on another device can verify it.
/// Offline or guest issuing still works locally; the caller surfaces the
/// sync status honestly instead of pretending it synced.
class PassSyncService {
  const PassSyncService();

  /// True when a signed-in session exists to write with.
  bool get canSync {
    if (!FirebaseConfig.isInitialised) return false;
    try {
      return FirebaseAuth.instance.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  /// Writes the pass to Firestore. Returns true on success, false when
  /// signed out, offline, or rules reject it. Never throws.
  Future<bool> syncPass(BusPass pass) async {
    if (!canSync) return false;
    try {
      await FirebaseFirestore.instance
          .collection('passes')
          .doc(pass.serial)
          .set(<String, dynamic>{
        ...pass.toJson(),
        'updatedAt': FieldValue.serverTimestamp(),
      }).timeout(const Duration(seconds: 8));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Marks a revoked pass in Firestore, best effort.
  Future<bool> syncRevoked(BusPass pass) async {
    if (!canSync) return false;
    try {
      await FirebaseFirestore.instance
          .collection('passes')
          .doc(pass.serial)
          .set(<String, dynamic>{
        'revoked': true,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)).timeout(const Duration(seconds: 8));
      return true;
    } catch (_) {
      return false;
    }
  }
}
