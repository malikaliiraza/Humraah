import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../models/bus_pass.dart';

/// Tamper-evident QR payload for an office-issued bus pass.
///
/// The payload carries the pass id, student id, route and expiry plus a
/// SHA-256 checksum over those fields and an app salt. Editing any field
/// (a fake name, a later expiry, flipping the sample flag) breaks the
/// checksum and the scanner rejects it.
///
/// Honest limit: the salt ships inside the app, so this is demo-grade
/// tamper evidence, not real signing. Production must sign passes on a
/// server with a private key the app never sees (see README).
class PassQr {
  static const String _salt = 'humrah-pass-v1-demo-salt';
  static const String typeTag = 'humrah-pass';

  static String checksum({
    required String passId,
    required String studentId,
    required String routeId,
    required String expiryIso,
    required bool sample,
    required String issuedBy,
  }) {
    final raw =
        '$_salt|$passId|$studentId|$routeId|$expiryIso|$sample|$issuedBy';
    return sha256.convert(utf8.encode(raw)).toString().substring(0, 32);
  }

  /// QR string for [pass]. Sample and legacy (not office-issued) passes
  /// are marked so the scanner rejects them for boarding.
  static String encode(BusPass pass) {
    final expiry = pass.validUntil?.toIso8601String() ?? '';
    final sample = pass.isSample;
    final issuedBy = pass.issuedBy ?? 'none';
    return jsonEncode(<String, dynamic>{
      'type': typeTag,
      'v': 1,
      'passId': pass.serial,
      'studentId': pass.studentId,
      'studentName': pass.studentName,
      'routeId': pass.routeId,
      'routeName': pass.routeName,
      'expiry': expiry,
      'sample': sample,
      'issuedBy': issuedBy,
      'checksum': checksum(
        passId: pass.serial,
        studentId: pass.studentId,
        routeId: pass.routeId,
        expiryIso: expiry,
        sample: sample,
        issuedBy: issuedBy,
      ),
    });
  }

  static bool looksLikePass(String code) {
    return code.contains('"$typeTag"') || code.contains(typeTag);
  }
}

enum PassValidation {
  valid,
  sample,
  tampered,
  expired,
  notOfficeIssued,
  badFormat,
}

class PassScanResult {
  const PassScanResult(this.status,
      {this.studentName,
      this.studentId,
      this.routeName,
      this.expiry,
      this.passId});
  final PassValidation status;
  final String? studentName;
  final String? studentId;
  final String? routeName;
  final DateTime? expiry;
  final String? passId;
  bool get isValid => status == PassValidation.valid;
}

/// Pure validation of a scanned pass QR. No network needed.
class PassValidator {
  PassScanResult validate(String code, {DateTime? now}) {
    Map<String, dynamic> json;
    try {
      final decoded = jsonDecode(code.trim());
      if (decoded is! Map<String, dynamic>) {
        return const PassScanResult(PassValidation.badFormat);
      }
      json = decoded;
    } catch (_) {
      return const PassScanResult(PassValidation.badFormat);
    }
    if (json['type'] != PassQr.typeTag) {
      return const PassScanResult(PassValidation.badFormat);
    }
    final passId = json['passId'] as String? ?? '';
    final studentId = json['studentId'] as String? ?? '';
    final routeId = json['routeId'] as String? ?? '';
    final expiryIso = json['expiry'] as String? ?? '';
    final sample = json['sample'] == true;
    final issuedBy = json['issuedBy'] as String? ?? 'none';
    final expected = PassQr.checksum(
      passId: passId,
      studentId: studentId,
      routeId: routeId,
      expiryIso: expiryIso,
      sample: sample,
      issuedBy: issuedBy,
    );
    PassScanResult result(PassValidation s) => PassScanResult(s,
        studentName: json['studentName'] as String?,
        studentId: studentId,
        routeName: json['routeName'] as String?,
        expiry: DateTime.tryParse(expiryIso),
        passId: passId);
    if (json['checksum'] != expected) {
      return result(PassValidation.tampered);
    }
    if (sample) return result(PassValidation.sample);
    if (issuedBy != BusPass.officeIssuer) {
      return result(PassValidation.notOfficeIssued);
    }
    final expiry = DateTime.tryParse(expiryIso);
    if (expiry == null) return result(PassValidation.badFormat);
    if ((now ?? DateTime.now()).isAfter(expiry)) {
      return result(PassValidation.expired);
    }
    return result(PassValidation.valid);
  }
}
