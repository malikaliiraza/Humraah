import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saferide_campus/features/admin/data/admin_repository.dart';
import 'package:saferide_campus/features/auth/auth_service.dart';
import 'package:saferide_campus/features/auth/invite_service.dart';
import 'package:saferide_campus/features/routes/data/repositories/route_repository.dart';
import 'package:saferide_campus/features/tickets/data/trip_ticket_repository.dart';
import 'package:saferide_campus/features/tickets/domain/trip_ticket.dart';
import 'package:saferide_campus/features/tripsystem/trip_repository.dart';
import 'package:saferide_campus/features/tripsystem/trips_screen.dart';
import 'package:saferide_campus/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  AuthService admin() => AuthService(
        stage: AuthStage.ready,
        role: UserRole.office,
        isVerified: true,
        email: 'admin@riphah.edu.pk',
        workspaceId: 'riphah-test',
      );

  Future<({TripRepository repo, dynamic a, dynamic b})> twoTrips() async {
    final repo = TripRepository();
    await repo.load();
    final a = await repo.createTrip(
      auth: admin(),
      destination: 'Lahore',
      purpose: 'Study tour',
      date: DateTime(2026, 12, 20),
      departureTime: '8:00 AM',
      returnTime: '6:00 PM',
      routeName: 'Sahiwal-Lahore',
      from: 'Main Campus',
      to: 'Lahore',
      stops: const ['Okara'],
      busNumber: 'BUS-1',
    );
    final b = await repo.createTrip(
      auth: admin(),
      destination: 'Multan',
      purpose: 'Sports',
      date: DateTime(2026, 12, 20),
      departureTime: '8:00 AM',
      returnTime: '6:00 PM',
      routeName: 'Sahiwal-Multan',
      from: 'Main Campus',
      to: 'Multan',
      stops: const ['Khanewal'],
      busNumber: 'BUS-2',
    );
    return (repo: repo, a: a, b: b);
  }

  test('per-person per-trip codes are all different', () async {
    final (:repo, :a, :b) = await twoTrips();
    final codes = <String>{};
    for (final trip in [a, b]) {
      for (final (role, id) in [
        (UserRole.student, 'S-1'),
        (UserRole.teacher, 'T-1'),
        (UserRole.driver, 'D-1'),
        (UserRole.parent, 'P-1'),
      ]) {
        final asg = await repo.assignPerson(
            auth: admin(),
            trip: trip,
            personName: 'Person $id',
            identifier: id,
            role: role);
        expect(codes.add(asg.code), isTrue, reason: asg.code);
        if (asg.parentCode != null) {
          expect(codes.add(asg.parentCode!), isTrue);
        }
      }
    }
    expect(codes.length, 10); // 8 person codes + 2 parent codes
  });

  test('trip isolation: A teacher cannot verify B ticket', () async {
    final (:repo, :a, :b) = await twoTrips();
    final studentB = await repo.assignPerson(
        auth: admin(),
        trip: b,
        personName: 'Bilal',
        identifier: 'S-2',
        role: UserRole.student,
        paymentPaid: true,
        paymentAmountPkr: 500);
    final tickets = await const TripTicketRepository().tickets();
    final ticketB = tickets.firstWhere((t) => t.ticketId == studentB.ticketId);
    final now = DateTime.now();
    final scanA = TripTicketValidator().validate(
        ticketB.qrPayload(now), tickets,
        now: now, onlyTripId: a.tripId);
    expect(scanA.status, TripTicketValidation.wrongTrip);
    final scanB = TripTicketValidator().validate(
        ticketB.qrPayload(now), tickets,
        now: now, onlyTripId: b.tripId);
    expect(scanB.status, TripTicketValidation.valid);
    // B student is not visible to A-scoped student session.
    final authA = AuthService(
        stage: AuthStage.ready,
        role: UserRole.student,
        isVerified: true,
        email: 's1@example.com',
        verifiedIdentifier: 'S-2',
        tripId: a.tripId);
    expect(await const TripTicketRepository().visibleTickets(authA), isEmpty);
  });

  test('student code opens only that trip; parent code only that child',
      () async {
    final (:repo, :a, :b) = await twoTrips();
    final student = await repo.assignPerson(
        auth: admin(),
        trip: a,
        personName: 'Ali',
        identifier: 'F24-BSSE-0068',
        role: UserRole.student);
    await repo.assignPerson(
        auth: admin(),
        trip: b,
        personName: 'Other',
        identifier: 'F24-BSSE-0068',
        role: UserRole.student);
    final auth = AuthService(
        stage: AuthStage.verifyCode,
        email: 'ali@example.com',
        prefs: await SharedPreferences.getInstance());
    final messy = student.code.replaceAll('-', ' ').toLowerCase();
    final result = await auth.redeemInvite(messy, 'f24-bsse-0068');
    expect(result.ok, isTrue, reason: '${result.error}');
    expect(auth.tripId, a.tripId);
    expect(auth.role, UserRole.student);
    final visible = await const TripTicketRepository().visibleTickets(auth);
    expect(visible, hasLength(1));
    expect(visible.first.tripId, a.tripId);

    final parent = await repo.redeemCode(
        student.parentCode!, 'parent@example.com',
        email: 'parent@example.com');
    expect(parent.ok, isTrue);
    expect(parent.role, UserRole.parent);
    expect(parent.childIdentifier, 'F24-BSSE-0068');
    expect(parent.tripId, a.tripId);

    // Wrong identifier cannot take a code.
    final teacher = await repo.assignPerson(
        auth: admin(),
        trip: a,
        personName: 'Miss',
        identifier: 'T-9',
        role: UserRole.teacher);
    expect((await repo.redeemCode(teacher.code, 'WRONG')).error,
        RedeemError.mismatch);
    // Revoked code stays locked.
    await repo.revokeCode(teacher.assignmentId);
    expect((await repo.redeemCode(teacher.code, 'T-9')).error,
        RedeemError.revoked);
  });

  test('viewport meta prevents mobile zoom jump', () {
    final html = File('web/index.html').readAsStringSync();
    expect(html, contains('name="viewport"'));
    expect(html, contains('width=device-width, initial-scale=1.0'));
    expect(html, contains('name="theme-color"'));
  });

  testWidgets('sign-in form: PITB layout, no demo/guest, register fields',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(HumrahApp(
      repository: RouteRepository(routes: []),
      adminRepository: AdminRepository(),
      authService: AuthService(),
    ));
    await tester.pump();
    expect(find.text('Continue as guest'), findsNothing);
    expect(find.textContaining('Demo'), findsNothing);
    expect(find.textContaining('Sample'), findsNothing);
    expect(find.byKey(const Key('emailField')), findsOneWidget);
    expect(find.byKey(const Key('passwordField')), findsOneWidget);
    expect(find.byKey(const Key('passwordVisibilityToggle')), findsOneWidget);
    expect(find.byKey(const Key('forgotPasswordButton')), findsOneWidget);
    expect(find.text("Don't have an account?"), findsOneWidget);
    // Google is below the form and Register row.
    final googleY = tester.getTopLeft(find.text('Continue with Google')).dy;
    final registerY = tester.getTopLeft(find.text("Don't have an account?")).dy;
    final submitY =
        tester.getTopLeft(find.byKey(const Key('emailSubmitButton'))).dy;
    expect(submitY, lessThan(registerY));
    expect(registerY, lessThan(googleY));
    // Register: name, CNIC, confirm password + validation.
    await tester.ensureVisible(find.byKey(const Key('toggleAuthModeButton')));
    await tester.tap(find.byKey(const Key('toggleAuthModeButton')));
    await tester.pump();
    expect(find.byKey(const Key('fullNameField')), findsOneWidget);
    expect(find.byKey(const Key('cnicField')), findsOneWidget);
    expect(find.textContaining('XXXXX-XXXXXXX-X'), findsWidgets);
    expect(find.byKey(const Key('confirmPasswordField')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('cnicField')), '123');
    await tester.enterText(
        find.byKey(const Key('emailField')), 'a@example.com');
    await tester.enterText(find.byKey(const Key('passwordField')), 'secret1');
    await tester.enterText(
        find.byKey(const Key('confirmPasswordField')), 'secret2');
    await tester.ensureVisible(find.byKey(const Key('emailSubmitButton')));
    await tester.tap(find.byKey(const Key('emailSubmitButton')));
    await tester.pump();
    expect(find.text('Enter your full name'), findsOneWidget);
    expect(find.textContaining('valid CNIC'), findsOneWidget);
    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'full tap flow: admin workspace -> create trip -> assign teacher, '
      'student, driver -> codes -> student redeem opens trip ticket',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final repo = TripRepository();
    await repo.load();
    final auth = admin();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthService>.value(value: auth),
        ChangeNotifierProvider<TripRepository>.value(value: repo),
      ],
      child: const MaterialApp(home: Scaffold(body: TripsScreen())),
    ));
    await tester.pump();
    expect(find.textContaining('Demo'), findsNothing);
    await tester.tap(find.byKey(const Key('createTripButton')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('tripDestinationField')), 'Lahore');
    await tester.enterText(find.byKey(const Key('tripRouteField')), 'Route L');
    await tester.enterText(find.byKey(const Key('tripFromField')), 'Campus');
    await tester.enterText(find.byKey(const Key('tripToField')), 'Lahore');
    await tester.enterText(find.byKey(const Key('tripBusField')), 'BUS-9');
    await tester.ensureVisible(find.byKey(const Key('saveTripButton')));
    await tester.tap(find.byKey(const Key('saveTripButton')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Lahore'), findsWidgets);
    await tester.tap(find.textContaining('Lahore').first);
    await tester.pumpAndSettle();

    Future<String> assign(String roleLabel, String name, String id) async {
      await tester.ensureVisible(find.byKey(const Key('assignRoleField')));
      await tester.tap(find.byKey(const Key('assignRoleField')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(roleLabel).last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('assignNameField')), name);
      await tester.enterText(find.byKey(const Key('assignIdField')), id);
      await tester.ensureVisible(find.byKey(const Key('assignPersonButton')));
      await tester.tap(find.byKey(const Key('assignPersonButton')));
      await tester.pumpAndSettle();
      final assignment = repo.assignments.firstWhere((a) => a.identifier == id);
      expect(find.textContaining(assignment.code), findsWidgets);
      return assignment.code;
    }

    final teacherCode = await assign('Teacher', 'Miss Sara', 'T-1');
    final studentCode = await assign('Student', 'Ali Raza', 'F24-BSSE-0068');
    final driverCode = await assign('Driver', 'Ahmed', 'D-1');
    expect({teacherCode, studentCode, driverCode}, hasLength(3));
    expect(teacherCode, startsWith('TCH-'));
    expect(studentCode, startsWith('STU-'));
    expect(driverCode, startsWith('DRV-'));

    // Student signs in and redeems: only this trip ticket opens.
    final studentAuth = AuthService(
        stage: AuthStage.verifyCode,
        email: 'ali@example.com',
        prefs: await SharedPreferences.getInstance());
    final result = await studentAuth.redeemInvite(studentCode, 'F24-BSSE-0068');
    expect(result.ok, isTrue, reason: '${result.error}');
    expect(studentAuth.stage, AuthStage.ready);
    final tickets =
        await const TripTicketRepository().visibleTickets(studentAuth);
    expect(tickets, hasLength(1));
    expect(tickets.first.studentName, 'Ali Raza');
    // Teacher of this trip verifies; re-scan is already used.
    final now = DateTime.now();
    final scan = TripTicketValidator().validate(tickets.first.qrPayload(now),
        await const TripTicketRepository().tickets(),
        now: now, onlyTripId: studentAuth.tripId);
    expect(scan.status, TripTicketValidation.valid);
    await const TripTicketRepository()
        .verifyBoarding(tickets.first.ticketId, 'Miss Sara');
    final rescan = TripTicketValidator().validate(tickets.first.qrPayload(now),
        await const TripTicketRepository().tickets(),
        now: now, onlyTripId: studentAuth.tripId);
    expect(rescan.status, TripTicketValidation.alreadyUsed);
  });
}
