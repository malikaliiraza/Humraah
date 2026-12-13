import 'package:flutter_test/flutter_test.dart';
import 'package:saferide_campus/features/pass/models/bus_pass.dart';

void main() {
  BusPass unpaidPass() {
    return const BusPass(
      serial: 'SRP-483920',
      studentName: 'Ali Raza',
      studentId: 'F24-BSSE-0068',
      routeId: 'route-a',
      routeName: 'Route A',
      semesterLabel: 'Fall 2026',
      feeAmountPkr: 12000,
      issuedBy: BusPass.officeIssuer,
    );
  }

  test('default semester label follows the month', () {
    expect(BusPass.defaultSemesterLabel(DateTime(2026, 1, 15)), 'Spring 2026');
    expect(BusPass.defaultSemesterLabel(DateTime(2026, 5, 31)), 'Spring 2026');
    expect(BusPass.defaultSemesterLabel(DateTime(2026, 6, 1)), 'Summer 2026');
    expect(BusPass.defaultSemesterLabel(DateTime(2026, 7, 20)), 'Summer 2026');
    expect(BusPass.defaultSemesterLabel(DateTime(2026, 8, 1)), 'Fall 2026');
    expect(BusPass.defaultSemesterLabel(DateTime(2026, 12, 3)), 'Fall 2026');
  });

  test('unpaid pass is not active and reports its status', () {
    final pass = unpaidPass();
    expect(pass.isActive, isFalse);
    expect(pass.isExpired, isFalse);
    expect(pass.statusLabel, 'Fee unpaid');
    expect(pass.daysLeft, 0);
    expect(pass.validRangeLabel, 'Not valid yet');
  });

  test('recording a payment activates the pass for one semester', () {
    final now = DateTime.now();
    final paid = unpaidPass().recordPayment(
      amount: 12000,
      method: 'JazzCash',
      paidAt: now,
    );

    expect(paid.feePaid, isTrue);
    expect(paid.paidVia, 'JazzCash');
    expect(paid.isActive, isTrue);
    expect(paid.isExpired, isFalse);
    expect(paid.statusLabel, 'Active');
    expect(paid.validFrom, DateTime(now.year, now.month, now.day));
    expect(
      paid.validUntil,
      DateTime(now.year, now.month, now.day).add(
        const Duration(days: BusPass.semesterLengthDays),
      ),
    );
    // Part of today has already passed, so the whole days left are just
    // under the full semester length.
    expect(paid.daysLeft, greaterThanOrEqualTo(178));
    expect(paid.daysLeft, lessThanOrEqualTo(180));
  });

  test('a pass paid long ago is expired', () {
    final paid = unpaidPass().recordPayment(
      amount: 12000,
      method: 'Cash at transport office',
      paidAt: DateTime.now().subtract(const Duration(days: 200)),
    );

    expect(paid.feePaid, isTrue);
    expect(paid.isActive, isFalse);
    expect(paid.isExpired, isTrue);
    expect(paid.statusLabel, 'Expired');
    expect(paid.daysLeft, 0);
  });

  test('paying a different amount records that amount', () {
    final paid = unpaidPass().recordPayment(
      amount: 9500,
      method: 'Bank transfer',
      paidAt: DateTime.now(),
    );
    expect(paid.feeAmountPkr, 9500);
    expect(paid.isActive, isTrue);
  });

  test('paid and unpaid passes survive a JSON round-trip', () {
    final unpaid = unpaidPass();
    final unpaidBack = BusPass.fromJson(unpaid.toJson());
    expect(unpaidBack.serial, unpaid.serial);
    expect(unpaidBack.studentName, 'Ali Raza');
    expect(unpaidBack.studentId, 'F24-BSSE-0068');
    expect(unpaidBack.routeName, 'Route A');
    expect(unpaidBack.semesterLabel, 'Fall 2026');
    expect(unpaidBack.feeAmountPkr, 12000);
    expect(unpaidBack.feePaid, isFalse);
    expect(unpaidBack.paidAt, isNull);
    expect(unpaidBack.validUntil, isNull);

    final paid = unpaid.recordPayment(
      amount: 12000,
      method: 'EasyPaisa',
      paidAt: DateTime(2026, 12, 3, 10, 30),
    );
    final paidBack = BusPass.fromJson(paid.toJson());
    expect(paidBack.feePaid, isTrue);
    expect(paidBack.paidVia, 'EasyPaisa');
    expect(paidBack.paidAt, DateTime(2026, 12, 3, 10, 30));
    expect(paidBack.validFrom, DateTime(2026, 12, 3));
    expect(
        paidBack.validUntil,
        DateTime(2026, 12, 3).add(
          const Duration(days: BusPass.semesterLengthDays),
        ));
    expect(paidBack.validRangeLabel, '3 Dec 2026 – 1 Jun 2027');
  });

  test('payment methods cover cash, bank and mobile wallets', () {
    expect(BusPass.paymentMethods, contains('Cash at transport office'));
    expect(BusPass.paymentMethods, contains('Bank transfer'));
    expect(BusPass.paymentMethods, contains('JazzCash'));
    expect(BusPass.paymentMethods, contains('EasyPaisa'));
  });
}
