import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saferide_campus/features/admin/data/admin_repository.dart';
import 'package:saferide_campus/features/admin/models/admin_student.dart';
import 'package:saferide_campus/features/attendance/data/attendance_repository.dart';
import 'package:saferide_campus/features/attendance/presentation/driver_mode_screen.dart';
import 'package:saferide_campus/features/attendance/presentation/driver_scan_screen.dart';
import 'package:saferide_campus/features/routes/data/repositories/route_repository.dart';
import 'package:saferide_campus/features/auth/auth_service.dart';
import 'package:saferide_campus/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  const ali = AdminStudent(
    id: 'STU-483920',
    name: 'Ali Raza',
    studentId: 'F24-BSSE-0068',
    routeId: 'route-a',
    routeName: 'Route A',
    feePaid: true,
    passSerial: 'SRP-483920',
  );
  const sara = AdminStudent(
    id: 'STU-483921',
    name: 'Sara Ahmed',
    studentId: 'F24-BSSE-0071',
    routeId: 'route-a',
    routeName: 'Route A',
  );
  const bilal = AdminStudent(
    id: 'STU-483922',
    name: 'Bilal Ahmed',
    studentId: 'F24-BSSE-0099',
    routeId: 'route-b',
    routeName: 'Route B',
    feePaid: true,
  );

  Future<AdminRepository> adminWithStudents([
    List<AdminStudent> students = const <AdminStudent>[ali, sara, bilal],
  ]) async {
    final admin = AdminRepository();
    await admin.load();
    for (final student in students) {
      await admin.addStudent(student);
    }
    return admin;
  }

  Future<void> pumpDriverMode(
    WidgetTester tester,
    AdminRepository admin,
    AttendanceRepository attendance,
  ) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<RouteRepository>.value(
            value: RouteRepository(),
          ),
          ChangeNotifierProvider<AdminRepository>.value(value: admin),
          ChangeNotifierProvider<AttendanceRepository>.value(
            value: attendance,
          ),
        ],
        child: const MaterialApp(home: DriverModeScreen()),
      ),
    );
    await tester.pump();
  }

  group('findStudentForCode', () {
    const students = <AdminStudent>[ali, sara, bilal];

    test('matches a student ID', () {
      expect(findStudentForCode(students, 'F24-BSSE-0068'), ali);
    });

    test('matches a recorded pass serial', () {
      expect(findStudentForCode(students, 'SRP-483920'), ali);
    });

    test('ignores case and surrounding whitespace', () {
      expect(findStudentForCode(students, '  srp-483920 '), ali);
      expect(findStudentForCode(students, 'f24-bsse-0071'), sara);
    });

    test('returns null for an unknown code or an empty code', () {
      expect(findStudentForCode(students, 'SRP-000000'), isNull);
      expect(findStudentForCode(students, '  '), isNull);
    });

    test('does not match an empty pass serial', () {
      // Sara has no pass serial recorded, so a blank code must not match her.
      expect(findStudentForCode(students, ''), isNull);
    });
  });

  testWidgets('route pick shows only the students enrolled on that route',
      (tester) async {
    final admin = await adminWithStudents();
    final attendance = AttendanceRepository();
    await attendance.load();
    await pumpDriverMode(tester, admin, attendance);

    expect(find.text('Ali Raza'), findsOneWidget);
    expect(find.text('Sara Ahmed'), findsOneWidget);
    expect(find.text('Bilal Ahmed'), findsNothing);
    expect(find.text('0 of 2 boarded'), findsOneWidget);

    await tester.tap(find.text('Route A'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Route B'));
    await tester.pumpAndSettle();

    expect(find.text('Bilal Ahmed'), findsOneWidget);
    expect(find.text('Ali Raza'), findsNothing);
    expect(find.text('0 of 1 boarded'), findsOneWidget);
  });

  testWidgets('tap marks a student boarded and the summary updates',
      (tester) async {
    final admin = await adminWithStudents();
    final attendance = AttendanceRepository();
    await attendance.load();
    await pumpDriverMode(tester, admin, attendance);

    await tester.tap(find.text('Ali Raza'));
    await tester.pump();

    expect(find.textContaining('Boarded '), findsOneWidget);
    expect(find.text('1 of 2 boarded'), findsOneWidget);
    expect(attendance.boardedCount('route-a', DateTime.now()), 1);

    // The second student is still unboarded.
    expect(find.text('Board'), findsOneWidget);
  });

  testWidgets('tapping a boarded student removes the record after confirm',
      (tester) async {
    final admin = await adminWithStudents();
    final attendance = AttendanceRepository();
    await attendance.load();
    await pumpDriverMode(tester, admin, attendance);

    await tester.tap(find.text('Ali Raza'));
    await tester.pump();
    expect(find.text('1 of 2 boarded'), findsOneWidget);

    await tester.tap(find.text('Ali Raza'));
    await tester.pump();
    expect(find.text('Remove boarding?'), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await tester.pump();

    expect(find.text('0 of 2 boarded'), findsOneWidget);
    expect(attendance.boardedCount('route-a', DateTime.now()), 0);
  });

  testWidgets('a route with no recorded students shows an honest empty state',
      (tester) async {
    final admin = await adminWithStudents(<AdminStudent>[]);
    final attendance = AttendanceRepository();
    await attendance.load();
    await pumpDriverMode(tester, admin, attendance);

    expect(find.textContaining('No students recorded for Route A yet'),
        findsOneWidget);
    expect(find.textContaining('Transport office dashboard'), findsOneWidget);
    await tester.scrollUntilVisible(
        find.text('Attendance is recorded on this device only.'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Attendance is recorded on this device only.'),
        findsOneWidget);
    // Driver sharing section is discoverable on this screen.
    expect(find.text('Share live location'), findsOneWidget);
  });

  testWidgets('home screen opens driver mode from its card', (tester) async {
    await tester.pumpWidget(
      HumrahApp(
        repository: RouteRepository(),
        adminRepository: AdminRepository(),
        authService: AuthService.demo(role: UserRole.driver),
      ),
    );
    await tester.pump();

    // The language switcher card at the top pushes the Driver mode card
    // below the fold in the default test viewport, so scroll to it first.
    await tester.scrollUntilVisible(find.text('Driver mode'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Driver mode'), findsOneWidget);
    await tester.tap(find.text('Driver mode'));
    await tester.pumpAndSettle();

    expect(find.text('Scan pass QR'), findsOneWidget);
    expect(find.textContaining('No students recorded for Route A yet'),
        findsOneWidget);
  });
}
