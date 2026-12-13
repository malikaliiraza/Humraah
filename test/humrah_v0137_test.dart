import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saferide_campus/features/admin/data/admin_repository.dart';
import 'package:saferide_campus/features/auth/auth_service.dart';
import 'package:saferide_campus/features/auth/invite_service.dart';
import 'package:saferide_campus/features/routes/data/repositories/route_repository.dart';
import 'package:saferide_campus/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pumpApp(WidgetTester tester, AuthService auth) async {
    tester.view.physicalSize = const Size(1920, 959);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(HumrahApp(
      repository: RouteRepository(),
      adminRepository: AdminRepository(),
      authService: auth,
    ));
    await tester.pump();
  }

  testWidgets(
      'exact sequence: admin create -> sign out -> signed-in redeem '
      'messy code -> student Home visible', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    // Admin (demo office) creates the code inside Admin.
    final invite = await InviteService(prefs: prefs).createInvite(
      role: UserRole.student,
      identifier: 'melicalyraza5@gmail.com',
      demo: true,
    );
    // Sign out, then signed-in user lands on verify screen.
    final auth = AuthService(
      stage: AuthStage.verifyCode,
      email: 'melicalyraza5@gmail.com',
      prefs: prefs,
    );
    await pumpApp(tester, auth);
    expect(find.text('Enter verification code'), findsOneWidget);

    final messy = invite.code.replaceAll('-', ' ').toLowerCase();
    await tester.enterText(find.byType(TextField).first, messy);
    await tester.ensureVisible(find.text('Verify and open'));
    await tester.tap(find.text('Verify and open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(auth.stage, AuthStage.ready);
    expect(find.text('Enter verification code'), findsNothing,
        reason: 'portion must open, not stay on verify screen');
    expect(find.text('Home'), findsWidgets,
        reason: 'student shell Home must be visible');
  });

  testWidgets('guest redeem opens demo portion, no connection error',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final invite = await InviteService(prefs: prefs).createInvite(
      role: UserRole.student,
      identifier: 'F24-BSSE-0068',
      demo: true,
    );
    final auth = AuthService(
      stage: AuthStage.verifyCode,
      isGuest: true,
      prefs: prefs,
    );
    await pumpApp(tester, auth);
    await tester.enterText(find.byType(TextField).first, invite.code);
    await tester.enterText(find.byType(TextField).last, 'f24-bsse-0068');
    await tester.ensureVisible(find.text('Verify and open'));
    await tester.tap(find.text('Verify and open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('connection'), findsNothing);
    expect(find.text('Enter verification code'), findsNothing);
    expect(find.text('Home'), findsWidgets);
  });

  for (final guest in [true, false]) {
    testWidgets(
        'verify buttons navigate in full app (guest=$guest): '
        'back to roles, preview demo, sign out', (tester) async {
      final prefs = await SharedPreferences.getInstance();
      AuthService fresh() => AuthService(
            stage: AuthStage.verifyCode,
            isGuest: guest,
            email: guest ? null : 'melicalyraza5@gmail.com',
            prefs: prefs,
          );

      // Back to roles -> role selection visible.
      var auth = fresh();
      await pumpApp(tester, auth);
      await tester
          .ensureVisible(find.byKey(const Key('verifyBackToRolesButton')));
      await tester.tap(find.byKey(const Key('verifyBackToRolesButton')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Enter verification code'), findsNothing,
          reason: 'Back to roles must leave verify screen');
      expect(auth.stage, AuthStage.chooseRole);

      // Preview demo -> role selection as guest.
      auth = fresh();
      await pumpApp(tester, auth);
      await tester.ensureVisible(find.byKey(const Key('verifyDemoButton')));
      await tester.tap(find.byKey(const Key('verifyDemoButton')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Enter verification code'), findsNothing,
          reason: 'Preview demo must leave verify screen');
      expect(auth.isGuest, isTrue);

      // Sign out -> landing/sign-in visible.
      auth = fresh();
      await pumpApp(tester, auth);
      await tester.ensureVisible(find.byKey(const Key('verifySignOutButton')));
      await tester.tap(find.byKey(const Key('verifySignOutButton')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Enter verification code'), findsNothing,
          reason: 'Sign out must leave verify screen');
      expect(auth.stage, AuthStage.signedOut);
      expect(find.text('Continue as guest'), findsWidgets);
    });
  }

  test('redeem persists verified/demo record for reload', () async {
    final prefs = await SharedPreferences.getInstance();
    final invite = await InviteService(prefs: prefs).createInvite(
      role: UserRole.student,
      identifier: 'melicalyraza5@gmail.com',
      demo: true,
    );
    final auth = AuthService(
      stage: AuthStage.verifyCode,
      email: 'melicalyraza5@gmail.com',
      prefs: prefs,
    );
    final result =
        await auth.redeemInvite(invite.code, 'melicalyraza5@gmail.com');
    expect(result.ok, isTrue);
    // Simulated reload: a fresh AuthService load path reads the
    // persisted record for this email and opens the portion.
    final restored = await AuthService.restoreForEmail(
        'melicalyraza5@gmail.com',
        prefs: prefs);
    expect(restored, isNotNull);
    expect(restored!.stage, AuthStage.ready);
    expect(restored.role, UserRole.student);
    expect(restored.isDemo, isTrue);
  });
}
