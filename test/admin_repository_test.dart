import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:saferide_campus/features/admin/data/admin_repository.dart';
import 'package:saferide_campus/features/admin/models/admin_bus.dart';
import 'package:saferide_campus/features/admin/models/admin_driver.dart';
import 'package:saferide_campus/features/admin/models/admin_student.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  const bus = AdminBus(
    id: 'BUS-483920',
    plateNumber: 'LEA-24-1234',
    capacity: 40,
    routeId: 'route-a',
    routeName: 'Route A',
  );
  const driver = AdminDriver(
    id: 'DRV-483920',
    name: 'Ahmed Khan',
    phone: '03001234567',
    licenceNo: 'LIC-12345',
    assignedBusId: 'BUS-483920',
    assignedBusPlate: 'LEA-24-1234',
  );
  const student = AdminStudent(
    id: 'STU-483920',
    name: 'Ali Raza',
    studentId: 'F24-BSSE-0068',
    routeId: 'route-a',
    routeName: 'Route A',
  );

  test('starts empty', () async {
    final admin = AdminRepository();
    await admin.load();
    expect(admin.buses, isEmpty);
    expect(admin.drivers, isEmpty);
    expect(admin.students, isEmpty);
    expect(admin.busCount, 0);
    expect(admin.driverCount, 0);
    expect(admin.studentCount, 0);
  });

  test('added records persist and load back', () async {
    final admin = AdminRepository();
    await admin.load();
    await admin.addBus(bus);
    await admin.addDriver(driver);
    await admin.addStudent(student);

    final reloaded = AdminRepository();
    await reloaded.load();
    expect(reloaded.busCount, 1);
    expect(reloaded.buses.first.plateNumber, 'LEA-24-1234');
    expect(reloaded.driverCount, 1);
    expect(reloaded.drivers.first.name, 'Ahmed Khan');
    expect(reloaded.studentCount, 1);
    expect(reloaded.students.first.studentId, 'F24-BSSE-0068');
  });

  test('update replaces the record with the same id', () async {
    final admin = AdminRepository();
    await admin.load();
    await admin.addBus(bus);

    await admin.updateBus(bus.copyWith(capacity: 30, isActive: false));
    expect(admin.busCount, 1);
    expect(admin.buses.first.capacity, 30);
    expect(admin.buses.first.isActive, isFalse);

    await admin.addDriver(driver);
    await admin.updateDriver(driver.copyWith(name: 'Bilal Ahmed'));
    expect(admin.driverCount, 1);
    expect(admin.drivers.first.name, 'Bilal Ahmed');

    await admin.addStudent(student);
    await admin.updateStudent(student.copyWith(feePaid: true));
    expect(admin.studentCount, 1);
    expect(admin.students.first.feePaid, isTrue);
  });

  test('remove deletes only that record', () async {
    final admin = AdminRepository();
    await admin.load();
    await admin.addBus(bus);
    await admin
        .addBus(bus.copyWith(id: 'BUS-000002', plateNumber: 'LEA-24-5678'));

    await admin.removeBus('BUS-483920');
    expect(admin.busCount, 1);
    expect(admin.buses.first.plateNumber, 'LEA-24-5678');
  });

  test('corrupt stored JSON loads as empty lists, not a crash', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      AdminRepository.busesKey: 'not-json',
      AdminRepository.driversKey: '[{broken',
      AdminRepository.studentsKey: jsonEncode(<Object>[
        student.toJson(),
        'not-a-record',
      ]),
    });
    final admin = AdminRepository();
    await admin.load();
    expect(admin.buses, isEmpty);
    expect(admin.drivers, isEmpty);
    // The one good student record still loads; the bad one is dropped.
    expect(admin.studentCount, 1);
    expect(admin.students.first.name, 'Ali Raza');
  });

  test('counts and per-route / per-bus lookups', () async {
    final admin = AdminRepository();
    await admin.load();
    await admin.addBus(bus);
    await admin.addDriver(driver);
    await admin.addStudent(student);
    await admin.addStudent(
      student.copyWith(
          id: 'STU-000002',
          name: 'Sara Ahmed',
          routeId: 'route-b',
          routeName: 'Route B'),
    );
    await admin.addDriver(
      const AdminDriver(
        id: 'DRV-000002',
        name: 'Usman Ali',
        phone: '03007654321',
        licenceNo: 'LIC-99999',
      ),
    );

    expect(admin.busCount, 1);
    expect(admin.driverCount, 2);
    expect(admin.studentCount, 2);
    expect(admin.studentsOnRoute('route-a').length, 1);
    expect(admin.studentsOnRoute('route-b').length, 1);
    expect(admin.studentsOnRoute('route-c'), isEmpty);
    expect(admin.driversOnBus('BUS-483920').length, 1);
    expect(admin.driversOnBus('BUS-000002'), isEmpty);
  });

  test('nextId looks like a prefix plus six digits', () {
    final admin = AdminRepository();
    expect(admin.nextId('BUS'), matches(RegExp(r'^BUS-\d{6}$')));
    expect(admin.nextId('DRV'), matches(RegExp(r'^DRV-\d{6}$')));
    expect(admin.nextId('STU'), matches(RegExp(r'^STU-\d{6}$')));
  });
}
