import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/app_localization.dart';
import 'core/app_theme.dart';
import 'core/firebase_config.dart';
import 'features/admin/data/admin_repository.dart';
import 'features/alerts/domain/parent_alert_service.dart';
import 'features/announcements/data/announcement_repository.dart';
import 'features/attendance/data/attendance_repository.dart';
import 'features/auth/auth_service.dart';
import 'features/auth/sign_in_screen.dart';
import 'features/auth/verify_code_screen.dart';
import 'features/branding/data/university_profile_repository.dart';
import 'features/routes/data/repositories/route_repository.dart';
import 'features/shell/app_shell.dart';
import 'features/sos/data/sos_repository.dart';
import 'features/sos/domain/sos_notification_service.dart';
import 'features/tripsystem/trip_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ParentAlertService.initNotifications();
  await SosNotificationService.initNotifications();
  // Firebase (Google sign-in + live buses) only when the deployer has
  // filled lib/core/firebase_config.dart. Failure never blocks guest
  // mode.
  await FirebaseConfig.initialise();
  // Real app only (demo removed in v0.14.0): starts empty, routes
  // and trips are created by the university Admin.
  final repository = RouteRepository(routes: []);
  await repository.loadCustomRoutes();
  await repository.loadRecordedHistory();
  final adminRepository = AdminRepository();
  await adminRepository.load();
  final attendanceRepository = AttendanceRepository();
  await attendanceRepository.load();
  final sosRepository = SosRepository();
  await sosRepository.load();
  final announcementRepository = AnnouncementRepository();
  await announcementRepository.load();
  final universityProfileRepository = UniversityProfileRepository();
  await universityProfileRepository.load();
  final languageService = await LanguageService.load();
  final authService = await AuthService.load();
  final tripRepository = TripRepository();
  await tripRepository.load();
  runApp(
    HumrahApp(
      repository: repository,
      adminRepository: adminRepository,
      attendanceRepository: attendanceRepository,
      sosRepository: sosRepository,
      announcementRepository: announcementRepository,
      universityProfileRepository: universityProfileRepository,
      languageService: languageService,
      authService: authService,
      tripRepository: tripRepository,
    ),
  );
}

/// Humrah (ہمراہ) v0.13.2, entry point.
///
/// Sign-in first: Continue with Google (real Firebase Auth when
/// configured) or guest mode for the university demo, then role
/// selection, then the five-page shell (Home, Live Track, Routes,
/// Alerts, More). Everything from earlier versions stays reachable:
/// routes with delay prediction, live GPS tracking, digital pass,
/// offline QR tickets, driver mode, admin dashboard and reports,
/// announcements, SOS, and configurable university branding, in
/// English and Urdu with full RTL mirroring.
class HumrahApp extends StatelessWidget {
  const HumrahApp({
    required this.repository,
    required this.adminRepository,
    this.attendanceRepository,
    this.sosRepository,
    this.announcementRepository,
    this.universityProfileRepository,
    this.languageService,
    this.authService,
    this.tripRepository,
    super.key,
  });

  final RouteRepository repository;
  final AdminRepository adminRepository;
  final AttendanceRepository? attendanceRepository;
  final SosRepository? sosRepository;
  final AnnouncementRepository? announcementRepository;
  final UniversityProfileRepository? universityProfileRepository;
  final LanguageService? languageService;

  /// Session/role store. Defaults to signed-out (sign-in page first).
  final AuthService? authService;
  final TripRepository? tripRepository;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<RouteRepository>.value(value: repository),
        ChangeNotifierProvider<AdminRepository>.value(value: adminRepository),
        ChangeNotifierProvider<AttendanceRepository>.value(
          value: attendanceRepository ?? AttendanceRepository(),
        ),
        ChangeNotifierProvider<SosRepository>.value(
          value: sosRepository ?? SosRepository(),
        ),
        ChangeNotifierProvider<AnnouncementRepository>.value(
          value: announcementRepository ?? AnnouncementRepository(),
        ),
        ChangeNotifierProvider<UniversityProfileRepository>.value(
          value: universityProfileRepository ?? UniversityProfileRepository(),
        ),
        ChangeNotifierProvider<LanguageService>.value(
          value: languageService ?? LanguageService(),
        ),
        ChangeNotifierProvider<AuthService>.value(
          value: authService ?? AuthService(),
        ),
        ChangeNotifierProvider<TripRepository>.value(
          value: tripRepository ?? TripRepository(),
        ),
      ],
      child: Consumer2<LanguageService, AuthService>(
        builder: (context, language, auth, _) {
          return MaterialApp(
            // Key by auth stage/role: changing `home` alone does NOT
            // replace the Navigator's current route, so redeem/buttons
            // changed state invisibly and the verify screen stayed.
            // A new key forces the Navigator to the new stage screen
            // (shell Home / roles / landing) immediately.
            key: ValueKey(
                '${auth.stage}-${auth.role}-${auth.isVerified}-${auth.tripId}'),
            title: 'Humrah - Smart University Transport',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            builder: (context, child) => Directionality(
              textDirection: language.language == AppLanguage.urdu
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: child ?? const SizedBox.shrink(),
            ),
            // Not const, so a language change rebuilds the whole tree
            // (nav labels, Guest label) immediately.
            home: switch (auth.stage) {
              // ignore: prefer_const_constructors
              AuthStage.signedOut => SignInScreen(),
              // ignore: prefer_const_constructors
              AuthStage.chooseRole => RoleSelectionScreen(),
              // ignore: prefer_const_constructors
              AuthStage.verifyCode => VerifyCodeScreen(),
              // ignore: prefer_const_constructors
              AuthStage.ready => AppShell(),
            },
          );
        },
      ),
    );
  }
}

/// Backwards-compatible name for older tests and embedders.
typedef SafeRideCampusApp = HumrahApp;
