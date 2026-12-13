import 'package:flutter_test/flutter_test.dart';
import 'package:saferide_campus/core/data_scope.dart';
import 'package:saferide_campus/features/auth/auth_service.dart';
import 'package:saferide_campus/features/routes/data/models/bus_route.dart';
import 'package:saferide_campus/features/tickets/data/trip_ticket_repository.dart';
import 'package:saferide_campus/features/tickets/domain/trip_ticket.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const routes = <BusRoute>[
    BusRoute(
        id: 'route-a',
        name: 'Route A',
        from: 'City',
        to: 'Campus',
        departureMinutes: 450),
    BusRoute(
        id: 'route-b',
        name: 'Route B',
        from: 'Station',
        to: 'Campus',
        departureMinutes: 480),
  ];

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<TripTicket> allot(AuthService auth,
      {String studentId = 'F24-BSSE-0068', bool paid = true}) {
    return const TripTicketRepository().allotTicket(
      auth: auth,
      studentName: 'Ali Raza',
      studentId: studentId,
      routeId: 'route-b',
      routeName: 'Route B',
      from: 'Railway Station',
      to: 'Main Campus',
      tripAt: DateTime.now().add(const Duration(hours: 2)),
      seat: '12A',
      paymentPaid: paid,
      paymentAmountPkr: 500,
    );
  }

  test('unique ticket IDs never repeat', () async {
    final office = AuthService.verified(role: UserRole.office);
    final ids = <String>{};
    for (var i = 0; i < 5; i++) {
      ids.add((await allot(office)).ticketId);
    }
    expect(ids.length, 5);
  });

  test('rotating QR: screenshot code rejected after window', () async {
    final office = AuthService.verified(role: UserRole.office);
    final ticket = await allot(office);
    final now = DateTime.now();
    final payload = ticket.qrPayload(now);
    expect(TripTicketValidator().validate(payload, [ticket], now: now).status,
        TripTicketValidation.valid);
    final later = now.add(const Duration(seconds: 31));
    expect(TripTicketValidator().validate(payload, [ticket], now: later).status,
        TripTicketValidation.expiredScreenshot);
  });

  test('teacher verify consumes; second scan used + duplicate alert', () async {
    final office = AuthService.verified(role: UserRole.office);
    final ticket = await allot(office);
    const repo = TripTicketRepository();
    final used = await repo.verifyBoarding(ticket.ticketId, 'Teacher A');
    expect(used.isUsed, isTrue);
    expect(used.verifiedBy, 'Teacher A');
    final payload = used.qrPayload(DateTime.now());
    final second = TripTicketValidator().validate(payload, [used]);
    expect(second.status, TripTicketValidation.alreadyUsed);
    final alert = await repo.recordDuplicateScan(used, 'Teacher B');
    expect(alert.ticketId, ticket.ticketId);
    expect((await repo.alerts()).length, 1);
  });

  test('unpaid ticket carries payment pending state', () async {
    final office = AuthService.verified(role: UserRole.office);
    final ticket = await allot(office, paid: false);
    expect(ticket.paymentPaid, isFalse);
    expect(ticket.paymentAmountPkr, 500);
  });

  test('student cannot allot for another student', () async {
    final student = AuthService.verified(role: UserRole.student);
    expect(() => allot(student, studentId: 'OTHER-ID'), throwsStateError);
    final own = await allot(student);
    expect(own.studentId, 'F24-BSSE-0068');
  });

  test('scoping: student/parent see only own route and tickets', () async {
    final office = AuthService.verified(role: UserRole.office);
    await allot(office);
    await allot(office, studentId: 'OTHER-ID');
    final parent = AuthService.verified(role: UserRole.parent);
    final visible = await const TripTicketRepository().visibleTickets(parent);
    expect(visible.length, 1);
    expect(visible.first.studentId, 'F24-BSSE-0068');
    final scopedRoutes = DataScope.visibleRoutes(parent, routes, {'route-b'});
    expect(scopedRoutes.map((r) => r.id), ['route-b']);
    expect(DataScope.alertVisible(parent, 'route-a', {'route-b'}), isFalse);
    expect(DataScope.alertVisible(parent, null, {'route-b'}), isTrue);
    // Office sees all routes.
    expect(DataScope.visibleRoutes(office, routes, {}).length, 2);
  });

  test('sample ticket scan marks sample', () {
    final sample = TripTicket.sample();
    final result = TripTicketValidator()
        .validate(sample.qrPayload(DateTime.now()), [sample]);
    expect(result.status, TripTicketValidation.sample);
  });
}
