import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saferide_campus/features/auth/auth_service.dart';
import 'package:saferide_campus/core/data_scope.dart';
import 'package:saferide_campus/features/auth/sign_in_screen.dart';
import 'package:saferide_campus/features/routes/data/repositories/route_repository.dart';
import 'package:saferide_campus/features/tickets/data/trip_ticket_repository.dart';
import 'package:saferide_campus/features/tickets/domain/trip_ticket.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('guest entry goes to role selection, then demo preview', () async {
    final auth = AuthService();
    expect(auth.stage, AuthStage.signedOut);
    await auth.continueAsGuest();
    expect(auth.stage, AuthStage.chooseRole);
    await auth.chooseRole(UserRole.teacher);
    expect(auth.stage, AuthStage.ready);
    expect(auth.role, UserRole.teacher);
    expect(auth.isDemo, isTrue);
  });

  test('signed-in role tap goes to verification, not inside', () async {
    final auth = AuthService(stage: AuthStage.chooseRole, email: 'a@b.com');
    await auth.chooseRole(UserRole.student);
    expect(auth.stage, AuthStage.verifyCode);
    expect(auth.pendingRole, UserRole.student);
    expect(auth.role, isNull);
    auth.backToRoles();
    expect(auth.stage, AuthStage.chooseRole);
  });

  test('student/parent/guest cannot allot a ticket; office can', () async {
    const repo = TripTicketRepository();
    Future<TripTicket> allot(AuthService auth) => repo.allotTicket(
          auth: auth,
          studentName: 'Sample Student',
          studentId: 'SAMPLE-ID',
          routeId: 'route-b',
          routeName: 'Route B',
          from: 'Railway Station',
          to: 'Main Campus',
          tripAt: DateTime.now().add(const Duration(hours: 2)),
        );
    await expectLater(allot(AuthService.demo()), throwsStateError);
    await expectLater(
        allot(AuthService.demo(role: UserRole.parent)), throwsStateError);
    await expectLater(
        allot(AuthService.verified(role: UserRole.student)), throwsStateError);
    final ticket = await allot(AuthService.demo(role: UserRole.office));
    expect(ticket.isSample, isTrue);
    expect(ticket.ticketId, startsWith('TKT-'));
  });

  test('demo ticket persists; verify consumes; rescan is already used',
      () async {
    const repo = TripTicketRepository();
    final ticket = await repo.ensureDemoTicket();
    final again = await repo.ensureDemoTicket();
    expect(again.ticketId, ticket.ticketId);
    final now = DateTime.now();
    var scan = TripTicketValidator()
        .validate(ticket.qrPayload(now), await repo.tickets(), now: now);
    expect(scan.status, TripTicketValidation.sample);
    await repo.verifyBoarding(ticket.ticketId, 'demo-teacher');
    scan = TripTicketValidator()
        .validate(ticket.qrPayload(now), await repo.tickets(), now: now);
    expect(scan.status, TripTicketValidation.alreadyUsed);
  });

  testWidgets('role screen after guest shows all roles + Admin/Setup',
      (tester) async {
    final auth = AuthService(stage: AuthStage.chooseRole, isGuest: true);
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthService>.value(
        value: auth,
        child: const MaterialApp(home: RoleSelectionScreen()),
      ),
    );
    await tester.pump();
    await tester.scrollUntilVisible(
        find.text('Admin / Set up a university'), 200);
    await tester.pump();
    for (final label in [
      'Student',
      'Parent',
      'Teacher',
      'Driver',
      'Transport Office',
      'Admin / Set up a university',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
  });

  test('demo student is scoped to own route only', () {
    final routes = [
      RouteRepository.sampleRoutes.first,
      RouteRepository.sampleRoutes[1],
    ];
    final visible =
        DataScope.visibleRoutes(AuthService.demo(), routes, {routes[1].id});
    expect(visible.map((r) => r.id), [routes[1].id]);
    expect(DataScope.isScoped(AuthService.demo()), isTrue);
  });

  testWidgets('verification code entry visible on role screen', (tester) async {
    final auth = AuthService(stage: AuthStage.chooseRole, isGuest: true);
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthService>.value(
        value: auth,
        child: const MaterialApp(home: RoleSelectionScreen()),
      ),
    );
    await tester.pump();
    await tester.scrollUntilVisible(
        find.text('I have a verification code'), 200);
    expect(find.text('I have a verification code'), findsOneWidget);
  });
}
