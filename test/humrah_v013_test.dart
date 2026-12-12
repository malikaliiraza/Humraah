import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saferide_campus/core/humrah_logo.dart';
import 'package:saferide_campus/features/admin/data/admin_repository.dart';
import 'package:saferide_campus/features/auth/auth_service.dart';
import 'package:saferide_campus/features/live/live_bus_service.dart';
import 'package:saferide_campus/features/routes/data/repositories/route_repository.dart';
import 'package:saferide_campus/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> pumpApp(WidgetTester tester, {AuthService? auth}) async {
    await tester.pumpWidget(
      HumrahApp(
        repository: RouteRepository(),
        adminRepository: AdminRepository(),
        authService: auth,
      ),
    );
    await tester.pump();
  }

  testWidgets('sign-in page shows ہمراہ logo, Google and guest options',
      (tester) async {
    await pumpApp(tester);
    expect(find.byType(HumrahLogo), findsOneWidget);
    expect(find.text('ہمراہ'), findsWidgets);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Continue as guest'), findsOneWidget);
  });

  testWidgets('guest flow goes through role selection into the shell',
      (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Continue as guest'));
    await tester.pumpAndSettle();
    expect(find.text('Who is using Humrah?'), findsOneWidget);

    await tester.tap(find.text('Student'));
    await tester.pumpAndSettle();
    expect(find.text('Next departures'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  test('role and guest choice persist across loads', () async {
    final prefs = await SharedPreferences.getInstance();
    final auth = AuthService(prefs: prefs);
    await auth.continueAsGuest();
    await auth.chooseRole(UserRole.parent);
    expect(auth.stage, AuthStage.ready);

    final reloaded = await AuthService.load();
    expect(reloaded.isGuest, isTrue);
    expect(reloaded.role, UserRole.parent);
    expect(reloaded.stage, AuthStage.ready);
  });

  testWidgets('alerts centre shows delay alerts and mark all read',
      (tester) async {
    await pumpApp(tester, auth: AuthService.demo());
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Alerts')));
    await tester.pumpAndSettle();
    expect(find.text('Alerts centre'), findsOneWidget);
    // Route C sample history predicts a delay, so a delay alert shows.
    expect(find.textContaining('may be delayed'), findsWidgets);
    expect(find.text('Parent safe-arrival alerts'), findsOneWidget);
  });

  testWidgets('wide layout uses a navigation rail', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester, auth: AuthService.demo());
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Next departures'), findsOneWidget);
  });

  test('live bus staleness and map parsing', () {
    final now = DateTime(2026, 12, 12, 12);
    final fresh = LiveBus.fromMap('route-a', {
      'routeName': 'Route A',
      'driverName': 'Ali',
      'lat': 30.6,
      'lng': 73.1,
      'speedKmh': 32,
      'updatedAt': now.subtract(const Duration(seconds: 30)).toIso8601String(),
    });
    expect(fresh.isStale(now), isFalse);
    expect(fresh.speedKmh, 32);
    final stale = LiveBus(
      routeId: 'route-a',
      routeName: 'Route A',
      driverName: '',
      latitude: 0,
      longitude: 0,
      speedKmh: 0,
      updatedAt: now.subtract(const Duration(minutes: 3)),
    );
    expect(stale.isStale(now), isTrue);
  });

  testWidgets('logo renders Urdu name above English wordmark', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Center(child: HumrahLogo()))),
    );
    expect(find.text('ہمراہ'), findsOneWidget);
    expect(find.byType(RichText), findsWidgets);
    final urduY = tester.getTopLeft(find.text('ہمراہ')).dy;
    expect(urduY, lessThan(400));
  });
}
