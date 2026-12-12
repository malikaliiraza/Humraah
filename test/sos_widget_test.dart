import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saferide_campus/features/admin/data/admin_repository.dart';
import 'package:saferide_campus/features/routes/data/repositories/route_repository.dart';
import 'package:saferide_campus/features/sos/data/sos_repository.dart';
import 'package:saferide_campus/features/sos/models/sos_alert.dart';
import 'package:saferide_campus/features/sos/presentation/sos_screen.dart';
import 'package:saferide_campus/features/auth/auth_service.dart';
import 'package:saferide_campus/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> pumpSos(WidgetTester tester, SosRepository sos) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<RouteRepository>.value(
            value: RouteRepository(),
          ),
          ChangeNotifierProvider<SosRepository>.value(value: sos),
        ],
        child: const MaterialApp(home: SosScreen()),
      ),
    );
    await tester.pump();
  }

  Future<void> raiseSos(
    WidgetTester tester, {
    String reason = 'Medical',
  }) async {
    await tester.tap(
      find.widgetWithText(ElevatedButton, 'SOS — Emergency'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Raise an SOS alert?'), findsOneWidget);
    await tester.ensureVisible(find.text(reason));
    await tester.tap(find.text(reason));
    await tester.pump();
    await tester.ensureVisible(find.text('Send SOS alert'));
    await tester.tap(find.text('Send SOS alert'));
    // The send captures GPS best-effort with a 10 s time limit, so
    // advance fake time past it (GPS is unavailable in tests) and let
    // the alert store and the sheet close.
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the big SOS button and an honest empty history',
      (tester) async {
    final sos = SosRepository();
    await sos.load();
    await pumpSos(tester, sos);

    expect(
      find.widgetWithText(ElevatedButton, 'SOS — Emergency'),
      findsOneWidget,
    );
    expect(find.text('No SOS alerts yet.'), findsOneWidget);
    expect(
      find.textContaining('needs a backend'),
      findsOneWidget,
    );
  });

  testWidgets('confirm sheet opens and sending creates the active card',
      (tester) async {
    final sos = SosRepository();
    await sos.load();
    await pumpSos(tester, sos);

    await raiseSos(tester);

    // The big button is replaced by the active alert card.
    expect(
      find.widgetWithText(ElevatedButton, 'SOS — Emergency'),
      findsNothing,
    );
    expect(find.text('SOS alert active'), findsOneWidget);
    // GPS is unavailable in tests, so the alert says so honestly.
    expect(find.text('Location unavailable'), findsWidgets);
    expect(sos.activeAlert, isNotNull);
    expect(sos.activeAlert?.reason, SosReason.medical);
    expect(sos.activeAlert?.studentName, 'Student');
    // The alert is in the history too, with its Active chip.
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('SOS alert raised — recorded on this phone.'),
        findsOneWidget);
  });

  testWidgets('confirm sheet offers every reason and the sample routes',
      (tester) async {
    final sos = SosRepository();
    await sos.load();
    await pumpSos(tester, sos);

    await tester.tap(
      find.widgetWithText(ElevatedButton, 'SOS — Emergency'),
    );
    await tester.pumpAndSettle();

    for (final reason in <String>[
      'Accident',
      'Bus breakdown',
      'Medical',
      'Harassment',
      'Other',
    ]) {
      expect(find.text(reason), findsOneWidget);
    }
    expect(find.text('No route selected'), findsOneWidget);

    await tester.tap(find.text('No route selected'));
    await tester.pumpAndSettle();
    expect(find.text('Route A'), findsWidgets);
    await tester.tap(find.text('Route A').last);
    await tester.pumpAndSettle();
    expect(find.text('Route A'), findsOneWidget);
  });

  testWidgets('cancelling asks first, then marks the alert cancelled',
      (tester) async {
    final sos = SosRepository();
    await sos.load();
    await pumpSos(tester, sos);
    await raiseSos(tester);

    await tester.tap(find.text('Cancel alert'));
    await tester.pump();
    expect(find.text('Cancel SOS alert?'), findsOneWidget);
    await tester.tap(find.text('Yes, cancel'));
    await tester.pump();

    expect(find.text('SOS alert active'), findsNothing);
    expect(find.text('Cancelled'), findsOneWidget);
    expect(sos.activeAlert, isNull);
    expect(sos.history.first.status, SosStatus.cancelled);
    // The big button is back for the next emergency.
    expect(
      find.widgetWithText(ElevatedButton, 'SOS — Emergency'),
      findsOneWidget,
    );
  });

  testWidgets('keeping the alert in the cancel dialog leaves it active',
      (tester) async {
    final sos = SosRepository();
    await sos.load();
    await pumpSos(tester, sos);
    await raiseSos(tester);

    await tester.tap(find.text('Cancel alert'));
    await tester.pump();
    await tester.tap(find.text('Keep alert'));
    await tester.pump();

    expect(find.text('SOS alert active'), findsOneWidget);
    expect(sos.activeAlert, isNotNull);
  });

  testWidgets('resolving ends the alert and shows it in the history',
      (tester) async {
    final sos = SosRepository();
    await sos.load();
    await pumpSos(tester, sos);
    await raiseSos(tester, reason: 'Accident');

    await tester.tap(find.text('Resolve'));
    await tester.pump();
    // The resolve snackbar queues behind the "SOS alert raised" one, so
    // advance in steps — one long jump leaves the first snackbar's hide
    // animation unfinished — until the queued one appears.
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 5));

    expect(find.text('SOS alert active'), findsNothing);
    expect(find.text('Resolved'), findsOneWidget);
    expect(find.text('SOS alert resolved.'), findsOneWidget);
    expect(sos.activeAlert, isNull);
  });

  testWidgets('home screen opens the SOS screen from its red card',
      (tester) async {
    await tester.pumpWidget(
      HumrahApp(
        repository: RouteRepository(),
        adminRepository: AdminRepository(),
        authService: AuthService.demo(),
      ),
    );
    await tester.pump();

    await tester.scrollUntilVisible(find.text('SOS — Emergency'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('SOS — Emergency'), findsOneWidget);
    await tester.tap(find.text('SOS — Emergency'));
    await tester.pumpAndSettle();

    expect(find.text('Raise an SOS alert?'), findsNothing);
    expect(find.text('No SOS alerts yet.'), findsOneWidget);
    expect(
      find.widgetWithText(ElevatedButton, 'SOS — Emergency'),
      findsOneWidget,
    );
  });

  testWidgets('home screen shows a red banner while an SOS is active',
      (tester) async {
    final sos = SosRepository();
    await sos.load();
    await sos.triggerAlert(reason: SosReason.medical);

    await tester.pumpWidget(
      HumrahApp(
        repository: RouteRepository(),
        adminRepository: AdminRepository(),
        authService: AuthService.demo(),
        sosRepository: sos,
      ),
    );
    await tester.pump();

    await tester.scrollUntilVisible(
        find.text('SOS alert active — tap to view'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('SOS alert active — tap to view'), findsOneWidget);
    await tester.tap(find.text('SOS alert active — tap to view'));
    await tester.pumpAndSettle();

    expect(find.text('SOS alert active'), findsOneWidget);
  });
}
