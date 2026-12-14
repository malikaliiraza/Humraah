import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saferide_campus/features/admin/data/admin_repository.dart';
import 'package:saferide_campus/features/auth/auth_service.dart';
import 'package:saferide_campus/features/routes/data/repositories/route_repository.dart';
import 'package:saferide_campus/main.dart';

class _MockAuth extends AuthService {
  int googleTaps = 0;
  int resetTaps = 0;

  @override
  Future<AuthResult> signInWithGoogle() async {
    googleTaps++;
    return const AuthResult.failure(AuthErrorKind.cancelled,
        code: 'mock-google');
  }

  @override
  Future<AuthResult> sendPasswordReset(String email) async {
    resetTaps++;
    return const AuthResult.success();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final size in [const Size(1280, 900), const Size(390, 844)]) {
    testWidgets(
        'v0.14.1 landing buttons always enabled/tappable with empty '
        'fields at ${size.width.toInt()}px', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final auth = _MockAuth();
      await tester.pumpWidget(HumrahApp(
        repository: RouteRepository(routes: []),
        adminRepository: AdminRepository(),
        authService: auth,
      ));
      await tester.pump();

      // Every landing control is enabled (non-null onPressed).
      final submit = tester
          .widget<ElevatedButton>(find.byKey(const Key('emailSubmitButton')));
      expect(submit.onPressed, isNotNull);
      final google = tester
          .widget<OutlinedButton>(find.byKey(const Key('googleSignInButton')));
      expect(google.onPressed, isNotNull);
      final register = tester
          .widget<TextButton>(find.byKey(const Key('toggleAuthModeButton')));
      expect(register.onPressed, isNotNull);
      final forgot = tester
          .widget<TextButton>(find.byKey(const Key('forgotPasswordButton')));
      expect(forgot.onPressed, isNotNull);

      // Tap Sign in with empty fields: validation under fields,
      // no grey disabled look, no crash.
      await tester.ensureVisible(find.byKey(const Key('emailSubmitButton')));
      await tester.tap(find.byKey(const Key('emailSubmitButton')));
      await tester.pump();
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      expect(
          find.text('Password must be at least 6 characters.'), findsOneWidget);

      // Forgot with empty email: clear message, tap works.
      await tester.ensureVisible(find.byKey(const Key('forgotPasswordButton')));
      await tester.tap(find.byKey(const Key('forgotPasswordButton')));
      await tester.pump();
      expect(find.textContaining('Enter your email'), findsOneWidget);

      // Google tap works with empty/invalid form fields.
      await tester.ensureVisible(find.byKey(const Key('googleSignInButton')));
      await tester.tap(find.byKey(const Key('googleSignInButton')));
      await tester.pump();
      expect(auth.googleTaps, 1);

      // Register tap works and shows the register form.
      await tester.ensureVisible(find.byKey(const Key('toggleAuthModeButton')));
      await tester.tap(find.byKey(const Key('toggleAuthModeButton')));
      await tester.pump();
      expect(find.byKey(const Key('fullNameField')), findsOneWidget);
      expect(find.byKey(const Key('cnicField')), findsOneWidget);
      // Back returns to sign in.
      await tester.ensureVisible(find.byKey(const Key('humrahBackButton')));
      await tester.tap(find.byKey(const Key('humrahBackButton')));
      await tester.pump();
      expect(find.byKey(const Key('fullNameField')), findsNothing);
      expect(find.byKey(const Key('googleSignInButton')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('v0.14.1 roles and verify screens have working Back',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final auth =
        AuthService(stage: AuthStage.chooseRole, email: 'a@example.com');
    await tester.pumpWidget(HumrahApp(
      repository: RouteRepository(routes: []),
      adminRepository: AdminRepository(),
      authService: auth,
    ));
    await tester.pump();
    expect(find.byKey(const Key('humrahBackButton')), findsOneWidget);
    // Open verify code, then Back returns to roles.
    await tester.ensureVisible(find.text('I have a verification code'));
    await tester.tap(find.text('I have a verification code'));
    await tester.pumpAndSettle();
    expect(find.text('Enter verification code'), findsOneWidget);
    await tester.tap(find.byKey(const Key('humrahBackButton')).first);
    await tester.pumpAndSettle();
    expect(find.text('I have a verification code'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('v0.14.1 tab title is English only, no Urdu tofu', () {
    final html = File('web/index.html').readAsStringSync();
    expect(
        html, contains('<title>Humrah - Smart University Transport</title>'));
    final title = html.split('<title>')[1].split('</title>')[0];
    expect(title.codeUnits.every((c) => c < 128), isTrue);
    expect(html, contains('name="description" content="Humrah - '));
  });
}
