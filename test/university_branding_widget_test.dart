import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saferide_campus/features/admin/data/admin_repository.dart';
import 'package:saferide_campus/features/branding/data/university_profile_repository.dart';
import 'package:saferide_campus/features/branding/models/university_profile.dart';
import 'package:saferide_campus/features/branding/presentation/university_branding_screen.dart';
import 'package:saferide_campus/features/branding/presentation/university_header.dart';
import 'package:saferide_campus/features/routes/data/repositories/route_repository.dart';
import 'package:saferide_campus/features/auth/auth_service.dart';
import 'package:saferide_campus/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> pumpBrandingScreen(
    WidgetTester tester,
    UniversityProfileRepository repository,
  ) async {
    // The branding screen is pushed from a root scaffold, like the
    // admin dashboard pushes it in the app — so saving pops back to a
    // screen where the confirmation SnackBar can show.
    await tester.pumpWidget(
      ChangeNotifierProvider<UniversityProfileRepository>.value(
        value: repository,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const UniversityBrandingScreen(),
                    ),
                  ),
                  child: const Text('Open branding'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Open branding'));
    await tester.pumpAndSettle();
  }

  testWidgets('UniversityHeader shows name, tagline and monogram',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: UniversityHeader(
            profile: UniversityProfile.defaultProfile,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Riphah International University'), findsOneWidget);
    expect(find.text('Sahiwal Campus'), findsOneWidget);
    expect(find.text('RI'), findsOneWidget);
    final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
    expect(avatar.backgroundColor, const Color(0xFF0C4444));
  });

  testWidgets('branding screen shows the current name prefilled',
      (tester) async {
    final repository = UniversityProfileRepository();
    await repository.load();
    await pumpBrandingScreen(tester, repository);

    final nameField = tester.widget<TextField>(find.byType(TextField).first);
    expect(nameField.controller?.text, 'Riphah International University');
    final taglineField = tester.widget<TextField>(find.byType(TextField).at(1));
    expect(taglineField.controller?.text, 'Sahiwal Campus');
    // The preview header shows the same name as the name field.
    expect(find.text('Riphah International University'), findsWidgets);
  });

  testWidgets('saving with an empty name shows the error and does not save',
      (tester) async {
    final repository = UniversityProfileRepository();
    await repository.load();
    await pumpBrandingScreen(tester, repository);

    await tester.enterText(find.byType(TextField).first, '');
    await tester.tap(find.text('Save branding'));
    await tester.pump();

    expect(find.text('Enter a university name'), findsOneWidget);
    expect(repository.profile, UniversityProfile.defaultProfile);
  });

  testWidgets('tapping a colour chip updates the preview', (tester) async {
    final repository = UniversityProfileRepository();
    await repository.load();
    await pumpBrandingScreen(tester, repository);

    await tester.tap(find.text('Navy'));
    await tester.pump();

    final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
    expect(avatar.backgroundColor, const Color(0xFF1E3A5F));
  });

  testWidgets('saving a new name persists it', (tester) async {
    final repository = UniversityProfileRepository();
    await repository.load();
    await pumpBrandingScreen(tester, repository);

    await tester.enterText(find.byType(TextField).first, 'Lahore University');
    await tester.tap(find.text('Save branding'));
    await tester.pumpAndSettle();

    expect(repository.profile.name, 'Lahore University');
    expect(find.text('University branding saved'), findsOneWidget);
  });

  testWidgets('home screen header shows the university name and tagline',
      (tester) async {
    final profileRepository = UniversityProfileRepository();
    await profileRepository.load();
    await tester.pumpWidget(
      HumrahApp(
        repository: RouteRepository(),
        adminRepository: AdminRepository(),
        authService: AuthService.demo(),
        universityProfileRepository: profileRepository,
      ),
    );
    await tester.pump();

    await tester.scrollUntilVisible(
        find.text('Riphah International University'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Riphah International University'), findsOneWidget);
    expect(find.text('Sahiwal Campus'), findsOneWidget);
    expect(find.text('RI'), findsOneWidget);
  });
}
