import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saferide_campus/features/auth/auth_service.dart';
import 'package:saferide_campus/features/auth/invite_service.dart';
import 'package:saferide_campus/features/auth/verify_code_screen.dart';
import 'package:saferide_campus/features/branding/data/university_profile_repository.dart';
import 'package:saferide_campus/features/pass/data/bus_pass_repository.dart';
import 'package:saferide_campus/features/pass/domain/pass_qr.dart';
import 'package:saferide_campus/features/pass/models/bus_pass.dart';
import 'package:saferide_campus/features/pass/presentation/digital_pass_screen.dart';
import 'package:saferide_campus/features/routes/data/models/bus_route.dart';
import 'package:saferide_campus/core/app_theme.dart';
import 'package:saferide_campus/features/admin/data/admin_repository.dart';
import 'package:saferide_campus/features/routes/data/repositories/route_repository.dart';
import 'package:saferide_campus/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const route = BusRoute(
    id: 'route-a',
    name: 'Route A',
    from: 'Railway Station',
    to: 'Main Campus',
    departureMinutes: 450,
  );

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<BusPass> issueOffice({bool sampleOnly = false}) {
    return const BusPassRepository().issuePass(
      role: UserRole.office,
      studentName: 'Ali Raza',
      studentId: 'F24-BSSE-0068',
      route: route,
      semesterLabel: 'Fall 2026',
      feeAmountPkr: 12000,
      feePaid: true,
      receiptNo: 'R-101',
      sampleOnly: sampleOnly,
    );
  }

  group('pass trust model', () {
    test('student/parent/driver/guest cannot issue a pass', () async {
      for (final role in [
        UserRole.student,
        UserRole.parent,
        UserRole.driver,
        null,
      ]) {
        expect(
          () => const BusPassRepository().issuePass(
            role: role,
            studentName: 'Fake',
            studentId: 'X',
            route: route,
            semesterLabel: 'Fall 2026',
            feeAmountPkr: 1,
            feePaid: true,
          ),
          throwsStateError,
        );
      }
    });

    test('office can issue; QR validates with student/route/expiry', () async {
      final pass = await issueOffice();
      expect(pass.isOfficeIssued, isTrue);
      expect(pass.receiptNo, 'R-101');
      expect(pass.validUntil!.difference(pass.validFrom!).inDays, 180);
      final result = PassValidator().validate(PassQr.encode(pass));
      expect(result.status, PassValidation.valid);
      expect(result.studentName, 'Ali Raza');
      expect(result.routeName, 'Route A');
      expect(result.expiry, isNotNull);
    });

    test('sample QR is rejected as sample', () {
      final result = PassValidator().validate(PassQr.encode(BusPass.sample()));
      expect(result.status, PassValidation.sample);
    });

    test('demo office pass is sample and rejected', () async {
      final pass = await issueOffice(sampleOnly: true);
      expect(pass.isSample, isTrue);
      expect(PassValidator().validate(PassQr.encode(pass)).status,
          PassValidation.sample);
    });

    test('tampered QR is rejected', () async {
      final pass = await issueOffice();
      final json = jsonDecode(PassQr.encode(pass)) as Map<String, dynamic>;
      json['studentName'] = 'Someone Else';
      json['expiry'] =
          DateTime.now().add(const Duration(days: 999)).toIso8601String();
      expect(PassValidator().validate(jsonEncode(json)).status,
          PassValidation.tampered);
    });

    test('expired pass is rejected', () async {
      final pass = (await issueOffice()).copyWith(
        validUntil: DateTime.now().subtract(const Duration(days: 1)),
      );
      expect(PassValidator().validate(PassQr.encode(pass)).status,
          PassValidation.expired);
    });

    test('legacy self-created pass is not office-issued', () {
      const legacy = BusPass(
        serial: 'SRP-1',
        studentName: 'Fake',
        studentId: 'X',
        routeId: 'route-a',
        routeName: 'Route A',
        semesterLabel: 'Fall 2026',
        feeAmountPkr: 1,
        feePaid: true,
      );
      final pass = legacy.copyWith(
          validUntil: DateTime.now().add(const Duration(days: 30)));
      expect(PassValidator().validate(PassQr.encode(pass)).status,
          PassValidation.notOfficeIssued);
    });
  });

  group('verification invites', () {
    InviteCode invite({
      DateTime? expiresAt,
      String? redeemedBy,
      bool revoked = false,
    }) {
      final now = DateTime.now();
      return InviteCode(
        code: 'HUM-7K2P-9QX4',
        role: UserRole.driver,
        identifier: 'F24-BSSE-0068',
        createdAt: now,
        expiresAt: expiresAt ?? now.add(const Duration(days: 7)),
        redeemedBy: redeemedBy,
        revoked: revoked,
      );
    }

    test('code format is readable HUM-XXXX-XXXX', () {
      expect(InviteService().generateCode(),
          matches(RegExp(r'^HUM-[A-Z2-9]{4}-[A-Z2-9]{4}$')));
    });

    test('wrong identifier, expired, used and revoked are rejected', () {
      expect(InviteService.checkRedeemable(invite(), identifier: 'OTHER'),
          RedeemError.mismatch);
      expect(
          InviteService.checkRedeemable(
              invite(
                  expiresAt: DateTime.now().subtract(const Duration(days: 1))),
              identifier: 'F24-BSSE-0068'),
          RedeemError.expired);
      expect(
          InviteService.checkRedeemable(invite(redeemedBy: 'uid1'),
              identifier: 'F24-BSSE-0068'),
          RedeemError.alreadyUsed);
      expect(
          InviteService.checkRedeemable(invite(revoked: true),
              identifier: 'F24-BSSE-0068'),
          RedeemError.revoked);
      expect(InviteService.checkRedeemable(null, identifier: 'F24-BSSE-0068'),
          RedeemError.notFound);
    });

    test('valid demo invite opens only its role, single use', () async {
      final service = InviteService();
      final created = await service.createInvite(
        role: UserRole.driver,
        identifier: 'F24-BSSE-0068',
        demo: true,
      );
      final result = await service.redeemDemo(created.code, 'f24-bsse-0068');
      expect(result.ok, isTrue);
      expect(result.role, UserRole.driver);
      final again = await service.redeemDemo(created.code, 'F24-BSSE-0068');
      expect(again.error, RedeemError.alreadyUsed);
    });

    test('role tap without code stays locked; verified switch blocked',
        () async {
      final locked = AuthService(
        stage: AuthStage.verifyCode,
        email: 'a@b.com',
      );
      await locked.chooseRole(UserRole.office);
      expect(locked.stage, AuthStage.verifyCode);
      expect(locked.role, isNull);
      expect(locked.isVerified, isFalse);

      final verified = AuthService.verified(role: UserRole.student);
      await verified.chooseRole(UserRole.office);
      expect(verified.role, UserRole.student);
      expect(verified.canDoRealOfficeActions, isFalse);
    });

    test('demo cannot do real office actions', () {
      final demo = AuthService.demo(role: UserRole.office);
      expect(demo.isDemo, isTrue);
      expect(demo.canDoRealOfficeActions, isFalse);
    });
  });

  Future<void> pumpPass(WidgetTester tester, AuthService auth) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<RouteRepository>.value(
              value: RouteRepository()),
          ChangeNotifierProvider<UniversityProfileRepository>.value(
              value: UniversityProfileRepository()),
          ChangeNotifierProvider<AuthService>.value(value: auth),
        ],
        child: const MaterialApp(home: DigitalPassScreen()),
      ),
    );
    await tester.pump();
  }

  testWidgets('student with no pass sees issued-by-office + SAMPLE',
      (tester) async {
    await pumpPass(tester, AuthService.demo());
    expect(
        find.textContaining('issued by the transport office'), findsOneWidget);
    expect(find.text('SAMPLE'), findsOneWidget);
    expect(find.text('Issue pass'), findsNothing);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('office sees the issue form', (tester) async {
    await pumpPass(tester, AuthService.demo(role: UserRole.office));
    expect(find.text('Issue a bus pass'), findsOneWidget);
    expect(find.text('Issue pass'), findsOneWidget);
    expect(find.text('Fee paid and verified'), findsOneWidget);
  });

  testWidgets('verify screen shows code gate', (tester) async {
    final auth = AuthService(
      stage: AuthStage.verifyCode,
      email: 'a@b.com',
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthService>.value(
        value: auth,
        child: const MaterialApp(home: VerifyCodeScreen()),
      ),
    );
    await tester.pump();
    expect(find.text('Enter verification code'), findsOneWidget);
    expect(find.text('Verify and open'), findsOneWidget);
    await tester.tap(find.text('Verify and open'));
    await tester.pump();
    expect(find.textContaining('Enter both'), findsOneWidget);
    expect(auth.stage, AuthStage.verifyCode);
  });

  testWidgets('selected nav item is deep teal pill with white icon',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      HumrahApp(
        repository: RouteRepository(),
        adminRepository: AdminRepository(),
        authService: AuthService.demo(),
      ),
    );
    await tester.pump();
    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    // Indicator is solid deep teal, not a pale wash.
    expect(rail.indicatorColor, AppTheme.primaryTeal);
    expect(rail.selectedIconTheme?.color, Colors.white);
    expect(rail.unselectedIconTheme?.color, AppTheme.primaryTealDark);
    expect(rail.selectedLabelTextStyle?.fontWeight, FontWeight.w700);
    // Contrast: white on deep teal is strong; dark teal on white too.
    double lum(Color c) => c.computeLuminance();
    final selectedContrast =
        (lum(Colors.white) + 0.05) / (lum(AppTheme.primaryTeal) + 0.05);
    final unselectedContrast =
        (lum(Colors.white) + 0.05) / (lum(AppTheme.primaryTealDark) + 0.05);
    expect(selectedContrast, greaterThan(7));
    expect(unselectedContrast, greaterThan(7));
    // Selected destination icon itself is white.
    final selectedIcons = tester
        .widgetList<Icon>(find.byIcon(Icons.home))
        .where((i) => i.color == Colors.white);
    expect(selectedIcons, isNotEmpty);
  });

  testWidgets('bottom NavigationBar selected indicator is deep teal',
      (tester) async {
    await tester.pumpWidget(
      HumrahApp(
        repository: RouteRepository(),
        adminRepository: AdminRepository(),
        authService: AuthService.demo(),
      ),
    );
    await tester.pump();
    final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(bar.indicatorColor, AppTheme.primaryTeal);
    final style = bar.labelTextStyle!.resolve({WidgetState.selected});
    expect(style?.color, AppTheme.primaryTeal);
    expect(style?.fontWeight, FontWeight.w700);
  });
}
