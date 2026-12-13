import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saferide_campus/features/admin/data/admin_repository.dart';
import 'package:saferide_campus/features/admin/models/admin_bus.dart';
import 'package:saferide_campus/features/admin/models/admin_driver.dart';
import 'package:saferide_campus/features/admin/models/admin_student.dart';
import 'package:saferide_campus/features/admin/presentation/admin_dashboard_screen.dart';
import 'package:saferide_campus/features/branding/data/university_profile_repository.dart';
import 'package:saferide_campus/features/routes/data/repositories/route_repository.dart';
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

  Future<void> pumpDashboard(
    WidgetTester tester,
    AdminRepository admin,
  ) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<RouteRepository>.value(
            value: RouteRepository(),
          ),
          ChangeNotifierProvider<AdminRepository>.value(value: admin),
          ChangeNotifierProvider<UniversityProfileRepository>.value(
            value: UniversityProfileRepository(),
          ),
        ],
        child: const MaterialApp(home: AdminDashboardScreen()),
      ),
    );
    await tester.pump();
  }

  testWidgets('empty dashboard shows honest empty states', (tester) async {
    final admin = AdminRepository();
    await admin.load();
    await pumpDashboard(tester, admin);

    expect(find.text('Transport office'), findsOneWidget);
    expect(find.text('Buses'), findsWidgets);
    expect(
      find.text(
          'No buses yet — the transport office adds them with the Add button.'),
      findsOneWidget,
    );
    expect(find.text('Records stay on this device'), findsOneWidget);
  });

  testWidgets('seeded dashboard shows counts and each tab list',
      (tester) async {
    final admin = AdminRepository();
    await admin.load();
    await admin.addBus(bus);
    await admin.addDriver(driver);
    await admin.addStudent(student);
    await pumpDashboard(tester, admin);

    // Summary cards: 1 bus, 1 driver, 1 student, 3 sample routes.
    expect(find.text('Buses'), findsWidgets);
    expect(find.text('Drivers'), findsWidgets);
    expect(find.text('Students'), findsWidgets);
    expect(find.text('Routes'), findsWidgets);
    expect(find.text('3'), findsOneWidget);

    // Buses tab is shown first.
    expect(find.text('LEA-24-1234'), findsOneWidget);
    expect(find.text('Capacity 40 • Route A'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);

    // Drivers tab shows the driver, not the bus.
    await tester.tap(find.widgetWithText(Tab, 'Drivers'));
    await tester.pumpAndSettle();
    expect(find.text('Ahmed Khan'), findsOneWidget);
    expect(find.text('Licence LIC-12345 • LEA-24-1234'), findsOneWidget);
    expect(find.text('Capacity 40 • Route A'), findsNothing);

    // Students tab shows the student, not the driver.
    await tester.tap(find.widgetWithText(Tab, 'Students'));
    await tester.pumpAndSettle();
    expect(find.text('Ali Raza'), findsOneWidget);
    expect(find.text('F24-BSSE-0068 • Route A'), findsOneWidget);
    expect(find.text('Unpaid'), findsOneWidget);
    expect(find.text('Ahmed Khan'), findsNothing);
  });

  testWidgets('routes section lists each route with its student count',
      (tester) async {
    final admin = AdminRepository();
    await admin.load();
    await admin.addStudent(student);
    await pumpDashboard(tester, admin);

    // The university branding card pushes the routes section below the
    // fold in the default test viewport, so scroll to it first. The
    // dashboard has several Scrollables (the tab lists), so name the
    // outer one — the first in tree order — as the scrollable.
    await tester.scrollUntilVisible(
      find.text('City Centre — Main Campus\n1 student • Departs 7:30 AM'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    // Admin page is longer now (Verification codes at the bottom), so
    // the Routes heading may have scrolled offstage.
    expect(find.text('Routes', skipOffstage: false), findsWidgets);
    expect(
      find.text(
        'Sample routes are marked Sample and cannot be changed. '
        'Routes you add are saved on this device only.',
      ),
      findsOneWidget,
    );
    expect(find.text('City Centre — Main Campus\n1 student • Departs 7:30 AM'),
        findsOneWidget);
    expect(
      find.text('Railway Station — Main Campus\n0 students • Departs 8:00 AM'),
      findsOneWidget,
    );
    // Sample routes are labelled as samples. The Add route action and
    // the custom-route edit and delete actions are covered by the
    // route entry sheet widget tests.
    expect(find.text('Sample'), findsWidgets);
  });
}
