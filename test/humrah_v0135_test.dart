import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saferide_campus/features/attendance/data/attendance_repository.dart';
import 'package:saferide_campus/features/auth/auth_service.dart';
import 'package:saferide_campus/features/tickets/data/trip_ticket_repository.dart';
import 'package:saferide_campus/features/tickets/presentation/qr_scan_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
      'desktop: ONE tap Verify completes boarding, re-scan already used',
      (tester) async {
    tester.view.physicalSize = const Size(1920, 959);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final attendance = AttendanceRepository();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthService>.value(
              value: AuthService.demo(role: UserRole.teacher)),
          ChangeNotifierProvider<AttendanceRepository>.value(value: attendance),
        ],
        child: const MaterialApp(home: QrScanScreen()),
      ),
    );
    await tester.pump();

    // Fill the demo sample code, then ONE tap on Verify.
    await tester.ensureVisible(find.text('Demo: fill sample ticket code'));
    await tester.tap(find.text('Demo: fill sample ticket code'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Verify / Allow boarding'));
    await tester.tap(find.text('Verify / Allow boarding'));
    await tester.pumpAndSettle();

    final verified = find.textContaining('VERIFIED');
    expect(verified, findsOneWidget);
    // Banner must be inside the desktop viewport, not below the fold.
    final rect = tester.getRect(verified);
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThanOrEqualTo(959));
    expect(find.textContaining('Allow boarding'), findsWidgets);
    expect(attendance.boardedTodayCount(), 1);
    expect((await const TripTicketRepository().tickets()).first.isUsed, isTrue);

    // Scan the same code again: EXPIRED / ALREADY USED + duplicate alert.
    await tester.ensureVisible(find.text('Demo: fill sample ticket code'));
    await tester.tap(find.text('Demo: fill sample ticket code'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Verify / Allow boarding'));
    await tester.tap(find.text('Verify / Allow boarding'));
    await tester.pumpAndSettle();

    expect(find.textContaining('EXPIRED / ALREADY USED'), findsOneWidget);
    expect(find.text('Duplicate scan alerts'), findsOneWidget);
    expect(await const TripTicketRepository().alerts(), hasLength(1));
    expect(attendance.boardedTodayCount(), 1,
        reason: 'duplicate scan must not board twice');

    // Demo reset restores a fresh sample and clears alerts.
    await tester
        .ensureVisible(find.text('Demo: reset sample ticket (try again)'));
    await tester.tap(find.text('Demo: reset sample ticket (try again)'));
    await tester.pumpAndSettle();
    expect(await const TripTicketRepository().alerts(), isEmpty);
    expect(attendance.boardedTodayCount(), 0);
  });
}
