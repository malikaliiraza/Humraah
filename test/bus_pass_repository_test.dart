import 'package:flutter_test/flutter_test.dart';
import 'package:saferide_campus/features/pass/data/bus_pass_repository.dart';
import 'package:saferide_campus/features/pass/models/bus_pass.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const repository = BusPassRepository();

  const pass = BusPass(
    serial: 'SRP-483920',
    studentName: 'Ali Raza',
    studentId: 'F24-BSSE-0068',
    routeId: 'route-a',
    routeName: 'Route A',
    semesterLabel: 'Fall 2026',
    feeAmountPkr: 12000,
  );

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('starts with no pass', () async {
    expect(await repository.loadPass(), isNull);
  });

  test('a saved pass loads back unchanged', () async {
    final paid = pass.recordPayment(
      amount: 12000,
      method: 'JazzCash',
      paidAt: DateTime(2026, 12, 3, 10, 30),
    );
    await repository.savePass(paid);

    final loaded = await repository.loadPass();
    expect(loaded, isNotNull);
    expect(loaded!.serial, 'SRP-483920');
    expect(loaded.studentName, 'Ali Raza');
    expect(loaded.feePaid, isTrue);
    expect(loaded.paidVia, 'JazzCash');
    expect(
        loaded.validUntil,
        DateTime(2026, 12, 3).add(
          const Duration(days: BusPass.semesterLengthDays),
        ));
  });

  test('saving again replaces the pass', () async {
    await repository.savePass(pass);
    await repository.savePass(pass.copyWith(semesterLabel: 'Spring 2027'));

    final loaded = await repository.loadPass();
    expect(loaded!.semesterLabel, 'Spring 2027');
  });

  test('clearing removes the pass', () async {
    await repository.savePass(pass);
    expect(await repository.loadPass(), isNotNull);

    await repository.clearPass();
    expect(await repository.loadPass(), isNull);
  });

  test('a corrupt stored pass loads as no pass, not a crash', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'saferide_bus_pass_v1': 'not-json',
    });
    expect(await repository.loadPass(), isNull);
  });

  test('pass ids look like HUM- plus a unique suffix', () {
    final serial = repository.nextSerial();
    expect(serial, matches(RegExp(r'^HUM-[A-Z0-9]+$')));
  });
}
