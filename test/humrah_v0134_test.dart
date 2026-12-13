import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saferide_campus/core/data_scope.dart';
import 'package:saferide_campus/features/auth/auth_service.dart';
import 'package:saferide_campus/features/routes/data/models/bus_route.dart';
import 'package:saferide_campus/features/tickets/data/trip_ticket_repository.dart';
import 'package:saferide_campus/features/tickets/domain/trip_ticket.dart';
import 'package:saferide_campus/features/workspace/workspace_service.dart';

BusRoute _route(String id) => BusRoute(
      id: id,
      name: 'Route $id',
      from: 'A',
      to: 'B',
      departureMinutes: 450,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('demo sample verifies once, re-scan already used + duplicate alert',
      () async {
    const repo = TripTicketRepository();
    final sample = await repo.ensureDemoTicket();
    final now = DateTime.now();
    final payload = sample.qrPayload(now);

    // Outside demo a sample is never valid.
    expect(
      TripTicketValidator().validate(payload, [sample], now: now).status,
      TripTicketValidation.sample,
    );
    // In demo it validates exactly once.
    final first = TripTicketValidator()
        .validate(payload, [sample], now: now, allowSample: true);
    expect(first.status, TripTicketValidation.valid);

    final used = await repo.verifyBoarding(sample.ticketId, 'teacher');
    expect(used.isUsed, isTrue);

    // ensureDemoTicket must NOT silently recreate a fresh sample.
    final again = await repo.ensureDemoTicket();
    expect(again.isUsed, isTrue);

    final second = TripTicketValidator()
        .validate(payload, await repo.tickets(), now: now, allowSample: true);
    expect(second.status, TripTicketValidation.alreadyUsed);

    // Even after the 30s window, re-scan reads already used.
    final later = TripTicketValidator().validate(payload, await repo.tickets(),
        now: now.add(const Duration(seconds: 35)), allowSample: true);
    expect(later.status, TripTicketValidation.alreadyUsed);

    await repo.recordDuplicateScan(used, 'teacher');
    expect(await repo.alerts(), hasLength(1));

    // Demo reset restores a fresh verifiable sample and clears alerts.
    final reset = await repo.resetDemoTicket();
    expect(reset.isUsed, isFalse);
    expect(await repo.alerts(), isEmpty);
    expect(
      TripTicketValidator()
          .validate(reset.qrPayload(DateTime.now()), [reset], allowSample: true)
          .status,
      TripTicketValidation.valid,
    );
  });

  test('home scoping: student/parent see only own route', () {
    final routes = [_route('route-a'), _route('route-b'), _route('route-c')];
    for (final role in [UserRole.student, UserRole.parent]) {
      final visible = DataScope.visibleRoutes(
          AuthService.demo(role: role), routes, {'route-b'});
      expect(visible.map((r) => r.id), ['route-b']);
    }
    final office = DataScope.visibleRoutes(
        AuthService.demo(role: UserRole.office), routes, {'route-b'});
    expect(office, hasLength(3));
  });

  test('parent link code stable per ticket and per student across views',
      () async {
    final sample = TripTicket.sample();
    expect(sample.stableParentLinkCode, 'PAR-DEMO-0001');
    expect(sample.copyWith(status: 'used').stableParentLinkCode,
        sample.stableParentLinkCode);
    expect(TripTicket.fromJson(sample.toJson()).stableParentLinkCode,
        sample.stableParentLinkCode);

    final service = ParentLinkService();
    final a = await service.codeForStudent('SAMPLE-ID', 'demo-uni');
    final b = await service.codeForStudent('SAMPLE-ID', 'other-uni');
    expect(b.code, a.code);
    final ensured =
        await service.ensureCode('PAR-DEMO-0001', 'SAMPLE-ID', 'demo-uni');
    final ensuredAgain =
        await service.ensureCode('PAR-DEMO-0001', 'SAMPLE-ID', 'x');
    expect(ensuredAgain.code, ensured.code);
  });
}
