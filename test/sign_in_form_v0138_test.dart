import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saferide_campus/core/app_localization.dart';
import 'package:saferide_campus/features/admin/data/admin_repository.dart';
import 'package:saferide_campus/features/auth/auth_service.dart';
import 'package:saferide_campus/features/routes/data/repositories/route_repository.dart';
import 'package:saferide_campus/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AppLocalizations.setCurrent(AppLanguage.english);
  });

  Future<AuthService> pumpSignIn(
    WidgetTester tester, {
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final auth = AuthService();
    await tester.pumpWidget(HumrahApp(
      repository: RouteRepository(),
      adminRepository: AdminRepository(),
      authService: auth,
    ));
    await tester.pump();
    return auth;
  }

  testWidgets('email form renders with Google and Register at mobile width',
      (tester) async {
    await pumpSignIn(tester);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Continue as guest'), findsNothing);
    expect(find.text('Register'), findsWidgets);
    expect(find.byKey(const Key('emailField')), findsOneWidget);
    expect(find.byKey(const Key('passwordField')), findsOneWidget);
    expect(find.byKey(const Key('emailSubmitButton')), findsOneWidget);
    expect(find.byKey(const Key('forgotPasswordButton')), findsOneWidget);
    expect(find.text('Sign in'), findsWidgets);
    expect(find.text('Version 0.14.3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('email form renders at desktop width without overflow',
      (tester) async {
    await pumpSignIn(tester, size: const Size(1280, 800));
    expect(find.byKey(const Key('emailField')), findsOneWidget);
    expect(find.byKey(const Key('passwordField')), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('invalid email and short password show validation errors',
      (tester) async {
    final auth = await pumpSignIn(tester);
    await tester.ensureVisible(find.byKey(const Key('emailField')));
    await tester.enterText(find.byKey(const Key('emailField')), 'not-email');
    await tester.enterText(find.byKey(const Key('passwordField')), '123');
    await tester.ensureVisible(find.byKey(const Key('emailSubmitButton')));
    await tester.tap(find.byKey(const Key('emailSubmitButton')));
    await tester.pump();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(
        find.text('Password must be at least 6 characters.'), findsOneWidget);
    expect(auth.stage, AuthStage.signedOut);
  });

  testWidgets('toggle switches between sign in and create account',
      (tester) async {
    await pumpSignIn(tester);
    await tester.ensureVisible(find.byKey(const Key('toggleAuthModeButton')));
    await tester.tap(find.byKey(const Key('toggleAuthModeButton')));
    await tester.pump();
    expect(find.text('Create your account'), findsOneWidget);
    expect(find.text('Already have an account?'), findsOneWidget);
    // Forgot password belongs to sign-in mode only.
    expect(find.byKey(const Key('forgotPasswordButton')), findsNothing);

    await tester.tap(find.byKey(const Key('toggleAuthModeButton')));
    await tester.pump();
    expect(find.text('Sign in'), findsWidgets);
    expect(find.text("Don't have an account?"), findsOneWidget);
    expect(find.byKey(const Key('forgotPasswordButton')), findsOneWidget);
  });

  testWidgets('password visibility toggle shows and hides the password',
      (tester) async {
    await pumpSignIn(tester);
    TextField passwordField() => tester.widget<TextField>(
          find.descendant(
            of: find.byKey(const Key('passwordField')),
            matching: find.byType(TextField),
          ),
        );
    expect(passwordField().obscureText, isTrue);
    await tester
        .ensureVisible(find.byKey(const Key('passwordVisibilityToggle')));
    await tester.tap(find.byKey(const Key('passwordVisibilityToggle')));
    await tester.pump();
    expect(passwordField().obscureText, isFalse);
    await tester.tap(find.byKey(const Key('passwordVisibilityToggle')));
    await tester.pump();
    expect(passwordField().obscureText, isTrue);
  });

  testWidgets('forgot password asks for an email first', (tester) async {
    await pumpSignIn(tester);
    await tester.ensureVisible(find.byKey(const Key('forgotPasswordButton')));
    await tester.tap(find.byKey(const Key('forgotPasswordButton')));
    await tester.pump();
    expect(
      find.text('Enter your email first, then tap Forgot password.'),
      findsOneWidget,
    );
  });

  group('auth error mapping', () {
    test('popup environment failures fall back to redirect', () {
      for (final code in [
        'popup-blocked',
        'auth/popup-blocked',
        'operation-not-supported-in-this-environment',
        'internal-error',
        'cancelled-popup-request',
      ]) {
        expect(AuthService.shouldFallbackToRedirect(code), isTrue,
            reason: code);
      }
    });

    test('a popup closed by the user does not redirect', () {
      expect(AuthService.shouldFallbackToRedirect('popup-closed-by-user'),
          isFalse);
      expect(AuthService.kindForCode('popup-closed-by-user'),
          AuthErrorKind.cancelled);
    });

    test('email errors map to specific message kinds', () {
      expect(AuthService.kindForCode('invalid-credential'),
          AuthErrorKind.invalidCredential);
      expect(AuthService.kindForCode('wrong-password'),
          AuthErrorKind.invalidCredential);
      expect(AuthService.kindForCode('user-not-found'),
          AuthErrorKind.userNotFound);
      expect(AuthService.kindForCode('email-already-in-use'),
          AuthErrorKind.emailInUse);
      expect(
          AuthService.kindForCode('weak-password'), AuthErrorKind.weakPassword);
      expect(
          AuthService.kindForCode('invalid-email'), AuthErrorKind.invalidEmail);
      expect(AuthService.kindForCode('network-request-failed'),
          AuthErrorKind.network);
      expect(AuthService.kindForCode('operation-not-allowed'),
          AuthErrorKind.providerDisabled);
      expect(AuthService.kindForCode('unauthorized-domain'),
          AuthErrorKind.unauthorizedDomain);
      expect(AuthService.kindForCode('something-new'), AuthErrorKind.unknown);
    });

    test('new sign-in strings exist in English and Urdu', () {
      const english = AppLocalizations(AppLanguage.english);
      const urdu = AppLocalizations(AppLanguage.urdu);
      expect(english.signInButton, 'Sign in');
      expect(urdu.signInButton, isNotEmpty);
      expect(urdu.signInButton, isNot(english.signInButton));
      expect(urdu.forgotPassword, isNotEmpty);
      expect(urdu.authErrorInvalidCredential, isNotEmpty);
      expect(english.versionLabel, 'Version 0.14.3');
      expect(urdu.versionLabel, contains('0.14.3'));
    });
  });
}
