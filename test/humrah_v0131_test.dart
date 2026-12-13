import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saferide_campus/core/role_gate.dart';
import 'package:saferide_campus/features/admin/data/admin_repository.dart';
import 'package:saferide_campus/features/admin/presentation/admin_dashboard_screen.dart';
import 'package:saferide_campus/features/announcements/data/announcement_repository.dart';
import 'package:saferide_campus/features/auth/auth_service.dart';
import 'package:saferide_campus/features/branding/data/university_profile_repository.dart';
import 'package:saferide_campus/features/routes/data/models/bus_route.dart';
import 'package:saferide_campus/features/routes/data/repositories/route_repository.dart';
import 'package:saferide_campus/features/routes/domain/delay_predictor.dart';
import 'package:saferide_campus/features/routes/presentation/route_card.dart';
import 'package:saferide_campus/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> pumpApp(WidgetTester tester, UserRole role) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      HumrahApp(
        repository: RouteRepository(),
        adminRepository: AdminRepository(),
        authService: AuthService.demo(role: role),
      ),
    );
    await tester.pump();
  }

  group('role gating', () {
    test('role access matrix', () {
      expect(UserRole.student.canUseOfficeTools, isFalse);
      expect(UserRole.student.canUseDriverTools, isFalse);
      expect(UserRole.parent.canScanTickets, isFalse);
      expect(UserRole.driver.canUseDriverTools, isTrue);
      expect(UserRole.driver.canUseOfficeTools, isFalse);
      expect(UserRole.office.canUseOfficeTools, isTrue);
      expect(UserRole.office.canScanTickets, isTrue);
    });

    testWidgets('student home and More hide office/driver/scan',
        (tester) async {
      await pumpApp(tester, UserRole.student);
      await tester.scrollUntilVisible(find.text('Quick actions'), 300);
      expect(find.text('Transport office'), findsNothing);
      expect(find.text('Driver mode'), findsNothing);
      expect(find.text('Scan ticket (conductor)'), findsNothing);
      expect(find.text('My bus pass'), findsOneWidget);

      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(find.text('Transport office'), findsNothing);
      expect(find.text('Driver mode'), findsNothing);
      expect(find.text('Scan ticket (conductor)'), findsNothing);
      expect(find.text('Reports'), findsNothing);
    });

    testWidgets('office sees admin, reports and scan in More', (tester) async {
      await pumpApp(tester, UserRole.office);
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(find.text('Transport office'), findsOneWidget);
      expect(find.text('Reports'), findsOneWidget);
      expect(find.text('Scan ticket (conductor)'), findsOneWidget);
    });

    testWidgets('student opening admin gets the gate state with Back',
        (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthService>.value(
              value: AuthService.demo(role: UserRole.student),
            ),
            ChangeNotifierProvider<AdminRepository>.value(
              value: AdminRepository(),
            ),
            ChangeNotifierProvider<RouteRepository>.value(
              value: RouteRepository(),
            ),
            ChangeNotifierProvider<UniversityProfileRepository>.value(
              value: UniversityProfileRepository(),
            ),
          ],
          child: const MaterialApp(home: AdminDashboardScreen()),
        ),
      );
      await tester.pump();
      expect(
        find.text('This area is for the transport office'),
        findsOneWidget,
      );
      expect(find.text('Back'), findsOneWidget);
      expect(find.text('Add bus'), findsNothing);
    });

    testWidgets('changing role in More re-gates immediately', (tester) async {
      await pumpApp(tester, UserRole.student);
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(find.text('Driver mode'), findsNothing);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Driver · Demo'));
      await tester.pumpAndSettle();
      expect(find.text('Driver mode'), findsOneWidget);
      expect(find.text('Scan ticket (conductor)'), findsOneWidget);
      expect(find.text('Transport office'), findsNothing);
    });
  });

  group('alerts dedupe and unread', () {
    test('duplicate announcement ids show once', () async {
      Map<String, dynamic> ann(String id, String title) => <String, dynamic>{
            'id': id,
            'title': title,
            'body': 'Body',
            'kind': 'general',
            'routeId': null,
            'routeName': null,
            'postedAt': DateTime(2026, 12, 12).toIso8601String(),
          };
      SharedPreferences.setMockInitialValues(<String, Object>{
        AnnouncementRepository.announcementsKey: jsonEncode(<Object>[
          ann('ANN-1', 'One'),
          ann('ANN-1', 'One again'),
          ann('ANN-2', 'Two'),
        ]),
      });
      final repository = AnnouncementRepository();
      await repository.load();
      expect(repository.announcements.length, 2);
      expect(repository.unreadCount, 2);
      await repository.markAllRead();
      expect(repository.unreadCount, 0);
    });

    testWidgets('opening Alerts clears the unread badge', (tester) async {
      final announcements = AnnouncementRepository();
      await announcements.load();
      expect(announcements.unreadCount, 2);
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        HumrahApp(
          repository: RouteRepository(),
          adminRepository: AdminRepository(),
          announcementRepository: announcements,
          authService: AuthService.demo(role: UserRole.student),
        ),
      );
      await tester.pump();
      // Seeded samples start unread: badge on the Alerts destination.
      expect(find.byType(Badge), findsWidgets);
      await tester.tap(find.text('Alerts'));
      await tester.pumpAndSettle();
      expect(find.text('Alerts centre'), findsOneWidget);
      // Parent toggle is parent-only.
      expect(find.text('Parent safe-arrival alerts'), findsNothing);
      final badges = tester
          .widgetList<Badge>(find.byType(Badge))
          .where((badge) => badge.label != null);
      expect(badges, isEmpty);
    });
  });

  group('delay window', () {
    const route = BusRoute(
      id: 'route-a',
      name: 'Route A',
      from: 'City Centre',
      to: 'Main Campus',
      departureMinutes: 450, // 7:30 AM
      observedDelaysMinutes: <int>[12, 15, 11, 14],
    );

    test('no delayed badge in the middle of the night', () {
      expect(delayBadgeRelevant(route, DateTime(2026, 12, 13, 0, 23)), isFalse);
      expect(delayBadgeRelevant(route, DateTime(2026, 12, 13, 12, 0)), isFalse);
    });

    test('badge is relevant near departure', () {
      expect(delayBadgeRelevant(route, DateTime(2026, 12, 13, 6, 30)), isTrue);
      expect(delayBadgeRelevant(route, DateTime(2026, 12, 13, 7, 45)), isTrue);
      expect(delayBadgeRelevant(route, DateTime(2026, 12, 13, 9, 30)), isFalse);
    });

    testWidgets('route card shows scheduled time outside the window',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RouteCard(
              route: route,
              prediction: const DelayPredictor().predict(route),
              usesRecordedHistory: false,
              now: DateTime(2026, 12, 13, 0, 23),
            ),
          ),
        ),
      );
      expect(find.text('Scheduled 7:30 AM'), findsOneWidget);
      expect(find.textContaining('Delayed'), findsNothing);
    });

    testWidgets('route card shows the delay near departure', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RouteCard(
              route: route,
              prediction: const DelayPredictor().predict(route),
              usesRecordedHistory: false,
              now: DateTime(2026, 12, 13, 7, 10),
            ),
          ),
        ),
      );
      expect(find.textContaining('Delayed about'), findsOneWidget);
    });
  });
}
