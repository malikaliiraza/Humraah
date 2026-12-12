import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saferide_campus/features/admin/data/admin_repository.dart';
import 'package:saferide_campus/features/auth/auth_service.dart';
import 'package:saferide_campus/features/routes/data/repositories/route_repository.dart';
import 'package:saferide_campus/main.dart';

void main() {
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
    await tester.scrollUntilVisible(find.text('Route A'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Route A'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('My bus pass'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('My bus pass'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Driver mode'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Driver mode'), findsOneWidget);
    expect(find.text('Scan ticket (conductor)'), findsWidgets);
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
    expect(find.text('Parent safe-arrival alerts'), findsOneWidget);

    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('More')));
    await tester.pumpAndSettle();
    expect(find.text('About Humrah'), findsWidgets);
    expect(find.text('Sign out'), findsOneWidget);
  });
}
