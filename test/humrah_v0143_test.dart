import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saferide_campus/core/app_localization.dart';
import 'package:saferide_campus/core/install_app_button.dart';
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

  Widget host(Widget child) => MaterialApp(
        home: Scaffold(
            body: Padding(padding: const EdgeInsets.all(16), child: child)),
      );

  testWidgets(
      'v0.14.3 Install app button visible, no prompt shows '
      'Chrome and iPhone instructions, Close dismisses', (tester) async {
    await tester.pumpWidget(host(const InstallAppButton(
      installedOverride: false,
      promptAvailableOverride: false,
    )));
    expect(find.byKey(const Key('installAppButton')), findsOneWidget);
    expect(find.text('Install app'), findsOneWidget);

    await tester.tap(find.byKey(const Key('installAppButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('installInstructionsDialog')), findsOneWidget);
    expect(find.text('Install Humrah on your phone'), findsOneWidget);
    expect(find.text('Android (Chrome)'), findsOneWidget);
    expect(find.textContaining('Install app'), findsWidgets);
    expect(find.textContaining('Add to Home screen'), findsWidgets);
    expect(find.text('iPhone (Safari)'), findsOneWidget);
    expect(find.textContaining('Add to Home Screen'), findsWidgets);

    await tester.tap(find.byKey(const Key('installInstructionsCloseButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('installInstructionsDialog')), findsNothing);
  });

  testWidgets(
      'v0.14.3 available prompt is triggered and accepting '
      'hides the button', (tester) async {
    var prompted = false;
    await tester.pumpWidget(host(InstallAppButton(
      installedOverride: false,
      promptAvailableOverride: true,
      promptOverride: () async {
        prompted = true;
        return true;
      },
    )));
    await tester.tap(find.byKey(const Key('installAppButton')));
    await tester.pumpAndSettle();
    expect(prompted, isTrue);
    expect(find.byKey(const Key('installAppButton')), findsNothing);
    expect(find.byKey(const Key('installInstructionsDialog')), findsNothing);
  });

  testWidgets('v0.14.3 button hidden when already installed', (tester) async {
    await tester.pumpWidget(host(const InstallAppButton(
      installedOverride: true,
      promptAvailableOverride: true,
    )));
    expect(find.byKey(const Key('installAppButton')), findsNothing);
  });

  testWidgets('v0.14.3 sign-in screen carries the Install app button',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(HumrahApp(
      repository: RouteRepository(),
      adminRepository: AdminRepository(),
      authService: AuthService(),
    ));
    await tester.pump();
    // Present in the tree; on web it renders unless already installed.
    expect(find.byType(InstallAppButton), findsOneWidget);
    expect(find.text('Version 0.14.3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test(
      'v0.14.3 index.html captures beforeinstallprompt, manifest '
      'standalone with icons', () {
    final index = File('web/index.html').readAsStringSync();
    expect(index, contains('beforeinstallprompt'));
    expect(index, contains('humrahPromptInstall'));
    expect(index, contains('display-mode: standalone'));
    final manifest = File('web/manifest.json').readAsStringSync();
    expect(manifest, contains('"display": "standalone"'));
    expect(manifest, contains('icons/Icon-192.png'));
    expect(manifest, contains('icons/Icon-512.png'));
    expect(File('web/icons/Icon-192.png').existsSync(), isTrue);
    expect(File('web/icons/Icon-512.png').existsSync(), isTrue);
    expect(File('web/icons/Icon-maskable-512.png').existsSync(), isTrue);
  });

  test('v0.14.3 install strings translated EN and UR', () {
    const en = AppLocalizations(AppLanguage.english);
    const ur = AppLocalizations(AppLanguage.urdu);
    expect(en.installApp, 'Install app');
    expect(ur.installApp, isNotEmpty);
    expect(ur.installApp, isNot(en.installApp));
    expect(ur.installChromeBody, contains('Install app'));
    expect(ur.installIphoneBody, contains('Add to Home Screen'));
  });
}
