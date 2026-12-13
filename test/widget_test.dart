import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saferide_campus/features/admin/data/admin_repository.dart';
import 'package:saferide_campus/features/auth/auth_service.dart';
import 'package:saferide_campus/features/routes/data/repositories/route_repository.dart';
import 'package:saferide_campus/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets('home dashboard shows ہمراہ branding and sample routes',
      (tester) async {
    await tester.pumpWidget(
      HumrahApp(
        repository: RouteRepository(),
        adminRepository: AdminRepository(),
        authService: AuthService.demo(),
      ),
    );
    await tester.pump();

    // Urdu name is primary, English wordmark under it in the logo.
    expect(find.text('ہمراہ'), findsWidgets);
    expect(find.text('Humrah'), findsWidgets);
    expect(find.text('Next departures'), findsOneWidget);
    await tester.pumpAndSettle();
    // v0.13.4: student Home next departures = own route only (Route B).
    await tester.scrollUntilVisible(find.text('Route B'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Route B'), findsOneWidget);
    expect(find.text('Route A'), findsNothing);
    await tester.scrollUntilVisible(find.text('My bus pass'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('My bus pass'), findsOneWidget);
    // Student role: driver mode and scanning are gated away (v0.13.1).
    expect(find.text('Driver mode'), findsNothing);
    expect(find.text('Scan ticket (conductor)'), findsNothing);
    expect(find.text('Transport office'), findsNothing);
  });

  testWidgets('bottom navigation switches pages', (tester) async {
    await tester.pumpWidget(
      HumrahApp(
        repository: RouteRepository(),
        adminRepository: AdminRepository(),
        authService: AuthService.demo(),
      ),
    );
    await tester.pump();

    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Routes')));
    await tester.pumpAndSettle();
    expect(find.text("Today's routes"), findsOneWidget);
    expect(find.text('Search routes'), findsOneWidget);

    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Alerts')));
    await tester.pumpAndSettle();
    expect(find.text('Alerts centre'), findsOneWidget);
    expect(find.text('Parent safe-arrival alerts'), findsNothing);

    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('More')));
    await tester.pumpAndSettle();
    expect(find.text('About Humrah'), findsWidgets);
    expect(find.text('Sign out'), findsOneWidget);
  });
}
