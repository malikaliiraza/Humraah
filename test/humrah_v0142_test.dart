import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saferide_campus/features/admin/data/admin_repository.dart';
import 'package:saferide_campus/features/attendance/data/attendance_repository.dart';
import 'package:saferide_campus/features/auth/auth_service.dart';
import 'package:saferide_campus/features/routes/data/repositories/route_repository.dart';
import 'package:saferide_campus/features/tickets/data/trip_ticket_repository.dart';
import 'package:saferide_campus/features/tickets/domain/trip_ticket.dart';
import 'package:saferide_campus/features/tickets/presentation/qr_scan_screen.dart';
import 'package:saferide_campus/features/tripsystem/trip_repository.dart';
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

  testWidgets(
      'v0.14.2 teacher manual ticket ID verifies once, re-scan expired, '
      'student code rejected with clear message', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repo = TripRepository();
    await repo.load();
    final trip = await repo.createTrip(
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
    final student = await repo.assignPerson(
        auth: admin(),
        trip: trip,
        personName: 'Ali Raza',
        identifier: 'S-1',
        role: UserRole.student,
        paymentPaid: true,
        paymentAmountPkr: 500);
    expect(student.ticketId, startsWith('TKT-'));

    // Validator level: manual ID valid, then used.
    var tickets = await const TripTicketRepository().tickets();
    expect(
        TripTicketValidator()
            .validateTicketId(student.ticketId!.toLowerCase(), tickets,
                onlyTripId: trip.tripId)
            .status,
        TripTicketValidation.valid);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthService>.value(
              value: AuthService(
                  stage: AuthStage.ready,
                  role: UserRole.teacher,
                  isVerified: true,
                  email: 'teacher@example.com',
                  tripId: trip.tripId)),
          ChangeNotifierProvider<AttendanceRepository>.value(
              value: AttendanceRepository()),
        ],
        child: const MaterialApp(home: QrScanScreen()),
      ),
    );
    await tester.pump();

    // Student verification code is not a ticket: clear message.
    await tester.enterText(find.byType(TextField).first, student.code);
    await tester.tap(find.text('Verify / Allow boarding'));
    await tester.pumpAndSettle();
    expect(find.textContaining('That is a verification code, not a ticket'),
        findsOneWidget);

    // Manual ticket ID (lowercase) verifies and consumes.
    await tester.tap(find.text('Scan another'));
    await tester.pump();
    await tester.enterText(
        find.byType(TextField).first, student.ticketId!.toLowerCase());
    await tester.tap(find.text('Verify / Allow boarding'));
    await tester.pumpAndSettle();
    expect(find.textContaining('VERIFIED'), findsOneWidget);
    tickets = await const TripTicketRepository().tickets();
    expect(tickets.firstWhere((t) => t.ticketId == student.ticketId).isUsed,
        isTrue);

    // Re-scan same ID: expired/already used + duplicate alert.
    await tester.tap(find.text('Scan another'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, student.ticketId!);
    await tester.tap(find.text('Verify / Allow boarding'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ALREADY USED'), findsWidgets);
    expect(await const TripTicketRepository().alerts(), isNotEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'v0.14.2 verified admin Change role / Enter another code '
      'tappable, returns to roles signed in', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final auth = AuthService(
        stage: AuthStage.ready,
        role: UserRole.office,
        isVerified: true,
        email: 'admin@riphah.edu.pk',
        displayName: 'Admin',
        workspaceId: 'riphah-test');
    await tester.pumpWidget(HumrahApp(
      repository: RouteRepository(routes: []),
      adminRepository: AdminRepository(),
      authService: auth,
    ));
    await tester.pump();
    await tester.tap(find.text('More').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('changeRoleButton')), findsOneWidget);
    expect(find.byKey(const Key('enterAnotherCodeButton')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('enterAnotherCodeButton')));
    await tester.tap(find.byKey(const Key('enterAnotherCodeButton')));
    await tester.pumpAndSettle();
    expect(auth.stage, AuthStage.chooseRole);
    expect(auth.isSignedIn, isTrue);
    expect(find.text('I have a verification code'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('v0.14.2 app title English everywhere, no Urdu tab title', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(main, contains("title: 'Humrah - Smart University Transport'"));
    expect(main, isNot(contains("title: 'ہمراہ")));
    final html = File('web/index.html').readAsStringSync();
    expect(
        html, contains('<title>Humrah - Smart University Transport</title>'));
  });
}
