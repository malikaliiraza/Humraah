import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saferide_campus/core/app_localization.dart';
import 'package:saferide_campus/features/auth/auth_service.dart';
import 'package:saferide_campus/features/auth/invite_service.dart';
import 'package:saferide_campus/features/auth/invites_screen.dart';
import 'package:saferide_campus/features/auth/verify_code_screen.dart';
import 'package:saferide_campus/features/workspace/workspace_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('demo Admin code redeems after sign-in on same device', () async {
    final prefs = await SharedPreferences.getInstance();
    // Admin in Demo creates the code.
    final invite = await InviteService(prefs: prefs).createInvite(
      role: UserRole.student,
      identifier: 'melicalyraza5@gmail.com',
      demo: true,
    );
    // Same person signs in with Google, enters code without dashes,
    // lower case, identifier in different case.
    final auth = AuthService(
      stage: AuthStage.verifyCode,
      email: 'melicalyraza5@gmail.com',
      prefs: prefs,
    );
    final messy = invite.code.replaceAll('-', ' ').toLowerCase();
    final result = await auth.redeemInvite(messy, 'MELICALYRAZA5@GMAIL.COM');
    expect(result.ok, isTrue, reason: '${result.error}');
    expect(result.isDemo, isTrue);
    expect(auth.stage, AuthStage.ready);
    expect(auth.role, UserRole.student);
    expect(auth.isDemo, isTrue); // labelled demo, not verified real
    expect(auth.canDoRealOfficeActions, isFalse);
    // Single use.
    final again = await InviteService(prefs: prefs).redeemForCurrentUser(
        invite.code, 'melicalyraza5@gmail.com',
        email: 'melicalyraza5@gmail.com');
    expect(again.error, RedeemError.alreadyUsed);
  });

  test('distinct errors: bad format, not found, mismatch', () async {
    final prefs = await SharedPreferences.getInstance();
    final service = InviteService(prefs: prefs);
    expect((await service.redeemForCurrentUser('XYZ', 'a@b.com')).error,
        RedeemError.badFormat);
    expect(
        (await service.redeemForCurrentUser('HUM-AAAA-BBBB', 'a@b.com')).error,
        RedeemError.notFound);
    final invite = await service.createInvite(
        role: UserRole.teacher, identifier: 'T-1', demo: true);
    expect((await service.redeemForCurrentUser(invite.code, 'OTHER')).error,
        RedeemError.mismatch);
  });

  test('university join code opens office for first-admin owner', () async {
    final prefs = await SharedPreferences.getInstance();
    final ws = await WorkspaceService(prefs: prefs).createWorkspace(
      name: 'Riphah',
      city: 'Sahiwal',
      campus: 'Main',
      ownerEmail: 'melicalyraza5@gmail.com',
    );
    final auth = AuthService(
        stage: AuthStage.verifyCode,
        email: 'melicalyraza5@gmail.com',
        prefs: prefs);
    final result =
        await auth.redeemInvite(ws.joinCode, 'melicalyraza5@gmail.com');
    expect(result.ok, isTrue, reason: '${result.error}');
    expect(auth.role, UserRole.office);
    expect(auth.isVerified, isTrue);
    expect(auth.canDoRealOfficeActions, isTrue);
    // Wrong person with the join code stays locked.
    final other = await InviteService(prefs: prefs).redeemForCurrentUser(
        ws.joinCode, 'someone@else.com',
        email: 'someone@else.com');
    expect(other.error, RedeemError.mismatch);
  });

  test('admin regenerate revokes old, new code redeems', () async {
    final prefs = await SharedPreferences.getInstance();
    final service = InviteService(prefs: prefs);
    final old = await service.createInvite(
        role: UserRole.driver, identifier: 'D-1', demo: true, expiryDays: 1);
    final fresh = await service.regenerateInvite(old, expiryDays: 30);
    expect(fresh.code, isNot(old.code));
    expect(
        (await service.redeemDemo(old.code, 'D-1')).error, RedeemError.revoked);
    expect((await service.redeemDemo(fresh.code, 'd-1')).ok, isTrue);
    final all = await service.localInvites();
    expect(all.firstWhere((i) => i.code == fresh.code).isUsed, isTrue);
    expect(all.firstWhere((i) => i.code == fresh.code).redeemedBy, isNotNull);
  });

  Future<AuthService> pumpVerify(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final auth = AuthService(
        stage: AuthStage.verifyCode, email: 'melicalyraza5@gmail.com');
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthService>.value(value: auth),
        ChangeNotifierProvider<LanguageService>.value(value: LanguageService()),
      ],
      child: const MaterialApp(home: VerifyCodeScreen()),
    ));
    await tester.pump();
    return auth;
  }

  for (final size in const [Size(1920, 959), Size(390, 844)]) {
    testWidgets('verify buttons work at $size', (tester) async {
      final auth = await pumpVerify(tester, size);
      for (final key in const [
        Key('verifyBackToRolesButton'),
        Key('verifySignOutButton'),
        Key('verifyDemoButton'),
      ]) {
        final finder = find.byKey(key);
        await tester.ensureVisible(finder);
        expect(tester.getSize(finder).height, greaterThanOrEqualTo(52));
      }
      await tester
          .ensureVisible(find.byKey(const Key('verifyBackToRolesButton')));
      await tester.tap(find.byKey(const Key('verifyBackToRolesButton')));
      await tester.pump();
      expect(auth.stage, AuthStage.chooseRole);

      // Sign out from a fresh verify state.
      final auth2 = await pumpVerify(tester, size);
      await tester.ensureVisible(find.byKey(const Key('verifySignOutButton')));
      await tester.tap(find.byKey(const Key('verifySignOutButton')));
      await tester.pump();
      expect(auth2.stage, AuthStage.signedOut);

      // Preview demo.
      final auth3 = await pumpVerify(tester, size);
      await tester.ensureVisible(find.byKey(const Key('verifyDemoButton')));
      await tester.tap(find.byKey(const Key('verifyDemoButton')));
      await tester.pump();
      expect(auth3.stage, AuthStage.chooseRole);
      expect(auth3.isGuest, isTrue);
    });
  }

  testWidgets('non-admin cannot see/create codes; admin can', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    for (final role in [
      UserRole.student,
      UserRole.parent,
      UserRole.teacher,
      UserRole.driver,
    ]) {
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthService>.value(
              value: AuthService.demo(role: role)),
          ChangeNotifierProvider<LanguageService>.value(
              value: LanguageService()),
        ],
        child: const MaterialApp(home: InvitesScreen()),
      ));
      await tester.pump();
      expect(find.byKey(const Key('adminCreateInviteButton')), findsNothing,
          reason: '$role must not manage codes');
    }
    // Admin (office demo) full procedure: create code in Admin section.
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthService>.value(
            value: AuthService.demo(role: UserRole.office)),
        ChangeNotifierProvider<LanguageService>.value(value: LanguageService()),
      ],
      child: const MaterialApp(home: InvitesScreen()),
    ));
    await tester.pump();
    expect(find.text('Verification codes'), findsWidgets);
    await tester.enterText(
        find.widgetWithText(TextField, 'Student ID or email'),
        'melicalyraza5@gmail.com');
    await tester
        .ensureVisible(find.byKey(const Key('adminCreateInviteButton')));
    await tester.tap(find.byKey(const Key('adminCreateInviteButton')));
    await tester.pumpAndSettle();
    expect(find.textContaining('HUM-'), findsWidgets);
    // Filters present.
    expect(find.text('Active'), findsWidgets);
    expect(find.text('Used'), findsWidgets);
    expect(find.text('Expired'), findsWidgets);
  });
}
