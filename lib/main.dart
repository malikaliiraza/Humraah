import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/app_localization.dart';
import 'core/app_theme.dart';
import 'features/admin/data/admin_repository.dart';
import 'features/alerts/domain/parent_alert_service.dart';
import 'features/announcements/data/announcement_repository.dart';
import 'features/attendance/data/attendance_repository.dart';
import 'features/branding/data/university_profile_repository.dart';
import 'features/home/presentation/home_screen.dart';
import 'features/routes/data/repositories/route_repository.dart';
import 'features/sos/data/sos_repository.dart';
import 'features/sos/domain/sos_notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ParentAlertService.initNotifications();
  await SosNotificationService.initNotifications();
  final repository = RouteRepository();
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
  runApp(
    SafeRideCampusApp(
      repository: repository,
      adminRepository: adminRepository,
      attendanceRepository: attendanceRepository,
      sosRepository: sosRepository,
      announcementRepository: announcementRepository,
      universityProfileRepository: universityProfileRepository,
      languageService: languageService,
    ),
  );
}

/// SafeRide Campus v0.12.1, entry point.
///
/// The app runs fully offline on the device: no backend, account, or API
/// key is needed. [RouteRepository] holds the routes: the bundled sample
/// routes, clearly marked, plus the custom routes the transport office
/// defines itself in the admin dashboard and saves on this device. Trips
/// recorded on this device replace the sample delays, live
/// GPS tracking runs on the trip screen, the live map shows the phone's
/// own GPS position on OpenStreetMap with the trail of fixes from the
/// current session, tickets are issued and validated on the phone, and
/// parent alerts fire as local notifications. The transport office's
/// buses, drivers and students live in [AdminRepository] and are managed
/// from the admin dashboard, and the driver's boarding attendance for
/// each route lives in [AttendanceRepository] and is marked from driver
/// mode. SOS emergency alerts raised from the home screen live in
/// [SosRepository] and fire as a local notification on this phone. The
/// transport office's announcements live in [AnnouncementRepository] and
/// are posted from the admin dashboard and read in the announcements
/// feed, with unread counts on the home screen. Admin reports
/// summarise the boarding records and recorded trips per route for a
/// chosen period, and can be shared as CSV from the admin dashboard.
/// The university's own name, tagline and brand colour live in
/// [UniversityProfileRepository] and are edited from the admin
/// dashboard, so any university can brand the app in-app instead of
/// the app being hard-coded to one campus. The app speaks English and
/// Urdu ([LanguageService]); the home screen's language switcher flips
/// the whole app immediately and the choice is remembered.
class SafeRideCampusApp extends StatelessWidget {
  const SafeRideCampusApp({
    required this.repository,
    required this.adminRepository,
    this.attendanceRepository,
    this.sosRepository,
    this.announcementRepository,
    this.universityProfileRepository,
    this.languageService,
    super.key,
  });

  final RouteRepository repository;
  final AdminRepository adminRepository;

  /// Attendance store; created here when a test or embedder does not pass
  /// one, so the home screen's boarded-today count always has a provider.
  final AttendanceRepository? attendanceRepository;

  /// SOS alert store; created here when a test or embedder does not pass
  /// one, so the home screen's SOS banner always has a provider.
  final SosRepository? sosRepository;

  /// Announcement store; created here when a test or embedder does not
  /// pass one, so the home screen's announcements card always has a
  /// provider.
  final AnnouncementRepository? announcementRepository;

  /// University profile store; created here when a test or embedder does
  /// not pass one, so the home screen's university header always has a
  /// provider.
  final UniversityProfileRepository? universityProfileRepository;

  /// Language store; created here when a test or embedder does not pass
  /// one, so the home screen's language switcher always has a provider.
  /// Defaults to English; the saved choice loads in [main].
  final LanguageService? languageService;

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
      ],
      // Rebuilds the whole app when the language changes, so every
      // screen re-reads its strings in the new language at once. Urdu
      // also mirrors the layout (right-to-left), so navigation, rows
      // and actions start from the right, the way Urdu reads.
      child: Consumer<LanguageService>(
        builder: (context, service, _) {
          return MaterialApp(
            title: service.localizations.appName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            builder: (context, child) => Directionality(
              textDirection: service.language == AppLanguage.urdu
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: child ?? const SizedBox.shrink(),
            ),
            home: const HomeScreen(),
          );
        },
      ),
    );
  }
}
