import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saferide_campus/features/admin/data/admin_repository.dart';
import 'package:saferide_campus/features/branding/data/university_profile_repository.dart';
import 'package:saferide_campus/features/pass/models/bus_pass.dart';
import 'package:saferide_campus/features/pass/presentation/digital_pass_screen.dart';
import 'package:saferide_campus/features/routes/data/repositories/route_repository.dart';
import 'package:saferide_campus/features/auth/auth_service.dart';
import 'package:saferide_campus/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> pumpPassScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<RouteRepository>.value(
            value: RouteRepository(),
          ),
          ChangeNotifierProvider<UniversityProfileRepository>.value(
            value: UniversityProfileRepository(),
          ),
        ],
        child: const MaterialApp(home: DigitalPassScreen()),
      ),
    );
    await tester.pump();
  }

  const pass = BusPass(
    serial: 'SRP-483920',
    studentName: 'Ali Raza',
    studentId: 'F24-BSSE-0068',
    routeId: 'route-a',
    routeName: 'Route A',
    semesterLabel: 'Fall 2026',
    feeAmountPkr: 12000,
  );

  testWidgets('no pass yet shows the setup form', (tester) async {
    await pumpPassScreen(tester);

    expect(
        find.textContaining('Set up your semester bus pass'), findsOneWidget);
    expect(find.text('Full name'), findsOneWidget);
    expect(find.text('Student ID (e.g. CMS number)'), findsOneWidget);
    expect(find.text('Semester (e.g. Fall 2026)'), findsOneWidget);
    expect(find.text('Create my bus pass'), findsOneWidget);
  });

  testWidgets('a paid pass shows the QR card and Active status',
      (tester) async {
    final paid = pass.recordPayment(
      amount: 12000,
      method: 'JazzCash',
      paidAt: DateTime.now(),
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      'saferide_bus_pass_v1': jsonEncode(paid.toJson()),
    });
    await pumpPassScreen(tester);

    expect(find.text('SRP-483920'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Ali Raza'), findsOneWidget);
    expect(find.text('Fall 2026'), findsOneWidget);
    expect(find.textContaining('Paid via JazzCash'), findsOneWidget);
    expect(find.text('Pay semester fee'), findsNothing);
  });

  testWidgets('an unpaid pass offers the fee button', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'saferide_bus_pass_v1': jsonEncode(pass.toJson()),
    });
    await pumpPassScreen(tester);

    expect(find.text('Fee unpaid'), findsOneWidget);
    expect(find.text('Pay semester fee'), findsOneWidget);
  });

  testWidgets('home screen shows the bus pass card', (tester) async {
    await tester.pumpWidget(
      HumrahApp(
        repository: RouteRepository(),
        adminRepository: AdminRepository(),
        authService: AuthService.demo(),
      ),
    );
    await tester.pump();

    await tester.scrollUntilVisible(find.text('My bus pass'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('My bus pass'), findsOneWidget);
    expect(find.textContaining('No pass yet'), findsOneWidget);
  });
}
