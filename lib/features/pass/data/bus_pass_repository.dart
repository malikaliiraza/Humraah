import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../auth/auth_service.dart';
import '../../routes/data/models/bus_route.dart';
import '../models/bus_pass.dart';

/// Persists the office-issued semester bus pass on this device, so it
/// survives restarts offline. Issuing is office-role only.
///
/// Storage is one JSON string in SharedPreferences — fully offline. A
/// corrupt entry loads as no pass, never fatal.
class BusPassRepository {
  const BusPassRepository();

  static const String _storageKey = 'saferide_bus_pass_v1';

  Future<BusPass?> loadPass() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null) return null;
    try {
      return BusPass.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // A corrupt pass must not crash the home screen.
      return null;
    }
  }

  Future<void> savePass(BusPass pass) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(pass.toJson()));
  }

  Future<void> clearPass() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }

  /// Next unique pass id for an office-issued pass.
  String nextSerial() {
    final millis = DateTime.now().millisecondsSinceEpoch;
    return 'HUM-${millis.toRadixString(36).toUpperCase()}';
  }

  /// Issues a pass. Only the transport office role may issue; students,
  /// parents, drivers and guests get a [StateError]. This is the trust
  /// boundary: a pass a student made themselves is worth nothing.
  Future<BusPass> issuePass({
    required UserRole? role,
    required String studentName,
    required String studentId,
    required BusRoute route,
    required String semesterLabel,
    required int feeAmountPkr,
    required bool feePaid,
    String? receiptNo,
    DateTime? issuedAt,
    bool sampleOnly = false,
  }) async {
    if (role != UserRole.office) {
      throw StateError('Only the transport office can issue a bus pass.');
    }
    final now = issuedAt ?? DateTime.now();
    final from = DateTime(now.year, now.month, now.day);
    final pass = BusPass(
      serial: nextSerial(),
      studentName: studentName,
      studentId: studentId,
      routeId: route.id,
      routeName: route.name,
      semesterLabel: semesterLabel,
      feeAmountPkr: feeAmountPkr,
      feePaid: feePaid,
      paidAt: feePaid ? now : null,
      paidVia: feePaid ? 'Transport office' : null,
      validFrom: feePaid ? from : null,
      validUntil: feePaid
          ? from.add(const Duration(days: BusPass.semesterLengthDays))
          : null,
      // Demo office issues sample passes only; the scanner rejects them.
      issuedBy: sampleOnly ? 'demo-office' : BusPass.officeIssuer,
      isSample: sampleOnly,
      issuedAt: now,
      receiptNo: (receiptNo == null || receiptNo.trim().isEmpty)
          ? null
          : receiptNo.trim(),
    );
    await savePass(pass);
    return pass;
  }
}
