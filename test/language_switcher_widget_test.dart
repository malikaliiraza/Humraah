import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saferide_campus/core/app_localization.dart';
import 'package:saferide_campus/features/admin/data/admin_repository.dart';
import 'package:saferide_campus/features/auth/auth_service.dart';
import 'package:saferide_campus/features/routes/data/repositories/route_repository.dart';
import 'package:saferide_campus/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(() {
    AppLocalizations.setCurrent(AppLanguage.english);
  });

  Future<void> pumpApp(WidgetTester tester,
      {LanguageService? languageService}) async {
    await tester.pumpWidget(
      HumrahApp(
        repository: RouteRepository(),
        adminRepository: AdminRepository(),
        authService: AuthService.demo(),
        languageService: languageService,
      ),
    );
    await tester.pump();
  }

  testWidgets('the language switcher flips the app to Urdu', (tester) async {
    await pumpApp(tester);
    expect(find.text('Next departures'), findsOneWidget);

    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('More')));
    await tester.pumpAndSettle();
    expect(find.text('Language'), findsOneWidget);

    await tester.tap(find.text('اردو'));
    await tester.pumpAndSettle();
    expect(find.text('مزید'), findsWidgets);
    expect(find.text('زبان'), findsWidgets);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Language'), findsOneWidget);
  });

  testWidgets('Urdu shows when Urdu was saved before', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      LanguageService.storageKey: 'ur',
    });
    final languageService = await LanguageService.load();
    await pumpApp(tester, languageService: languageService);

    expect(find.text('اگلی روانگیاں'), findsOneWidget);
    expect(find.text('Next departures'), findsNothing);
  });
}
