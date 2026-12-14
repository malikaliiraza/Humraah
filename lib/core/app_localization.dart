import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The languages Humrah (ہمراہ) speaks: English and Urdu.
///
/// Urdu mirrors the whole layout to right-to-left (see main.dart), so
/// rows, navigation and actions start from the right. Directional
/// icons (forward chevrons, route arrows) flip with it through
/// AppTheme.forwardChevron and directional arrow icons. Digits stay
/// Western (0-9) in both languages: one digit system, never mixed.
enum AppLanguage {
  english('en', 'English'),
  urdu('ur', 'اردو');

  const AppLanguage(this.code, this.nativeName);

  /// The BCP 47 code stored in [LanguageService.storageKey].
  final String code;

  /// How the language names itself in its own script.
  final String nativeName;

  /// The language for a stored code, or null when the code is unknown or
  /// corrupt — callers fall back to English.
  static AppLanguage? fromCode(String? code) {
    if (code == null) return null;
    for (final language in AppLanguage.values) {
      if (language.code == code) return language;
    }
    return null;
  }
}

/// Every user-visible string in the app, in English and Urdu.
///
/// Screens read the strings for the current language through
/// [AppLocalizations.of] (a widget) or [AppLocalizations.current] (plain
/// Dart code such as model label getters and notification text, which have
/// no [BuildContext]). [LanguageService] keeps [current] in sync whenever
/// the user switches language.
///
/// Strings with values inside them live here as `{placeholder}` templates
/// and are filled by the small methods below — screens never concatenate
/// literals around a number or a name, so translators (and Urdu word
/// order) stay in control of the whole sentence.
class AppLocalizations {
  const AppLocalizations(this.language);

  final AppLanguage language;

  /// The localizations for the language the app is currently showing.
  /// Defaults to English; [LanguageService] updates it on every switch.
  static AppLocalizations _current =
      const AppLocalizations(AppLanguage.english);

  static AppLocalizations get current => _current;

  static void setCurrent(AppLanguage language) {
    _current = AppLocalizations(language);
  }

  /// The localizations for [context]'s language. Falls back to [current]
  /// when the widget was pumped without a [LanguageService] (some widget
  /// tests pump single screens with their own providers), so those screens
  /// still render in the current language instead of crashing.
  ///
  /// Uses [Provider.of] with `listen: false` on purpose: the whole
  /// [MaterialApp] rebuilds when the language changes (see main.dart), so
  /// every screen re-reads the new language without each one subscribing.
  static AppLocalizations of(BuildContext context) {
    try {
      final service = Provider.of<LanguageService>(context, listen: false);
      return service.localizations;
    } on ProviderNotFoundException {
      return current;
    }
  }

  /// English localizations, used for the admin-report CSV export, which
  /// is always written in English so it opens cleanly in any spreadsheet
  /// and stays comparable across phones whatever language the app shows.
  static const AppLocalizations englishInstance =
      AppLocalizations(AppLanguage.english);

  /// All string keys, so tests can prove every English key has a
  /// non-empty Urdu translation.
  static Set<String> get keys => _en.keys.toSet();

  /// The string for [key] in this instance's language. Tests use this to
  /// prove every key is translated; screens use the named getters and
  /// methods instead.
  String valueFor(String key) => _t(key);

  static const Map<String, String> _en = <String, String>{
    'appName': 'ہمراہ',
    'cancel': 'Cancel',
    'delete': 'Delete',
    'deleteTitle': 'Delete {label}?',
    'cannotUndo': 'This cannot be undone.',
    'keep': 'Keep',
    'keepIt': 'Keep it',
    'saveChanges': 'Save changes',
    'add': 'Add',
    'edit': 'Edit',
    'done': 'Done',
    'remove': 'Remove',
    'tryAgain': 'Try again',
    'check': 'Check',
    'post': 'Post',
    'reset': 'Reset',
    'resetToDefault': 'Reset to default',
    'saveBranding': 'Save branding',
    'language': 'Language',
    'justNow': 'Just now',
    'yesterday': 'Yesterday',
    'today': 'Today',
    'last7Days': 'Last 7 days',
    'allTime': 'All time',
    'noRoute': 'No route',
    'noBus': 'No bus',
    'route': 'Route',
    'students': 'Students',
    'buses': 'Buses',
    'drivers': 'Drivers',
    'routes': 'Routes',
    'name': 'Name',
    'phone': 'Phone',
    'fullName': 'Full name',
    'am': 'AM',
    'pm': 'PM',
    'minutesAgo': '{n} min ago',
    'minutesAgoOne': '1 min ago',
    'hoursAgo': '{n}h ago',
    'hoursAgoOne': '1h ago',
    'busSingular': '1 bus',
    'busPlural': '{n} buses',
    'driverSingular': '1 driver',
    'driverPlural': '{n} drivers',
    'studentSingular': '1 student',
    'studentPlural': '{n} students',
    'requiredField': '{label} is required',
    // Home screen.
    'parentAlertsTitle': 'Parent safe-arrival alerts',
    'parentAlertsSubtitle':
        'A notification fires on this phone when the bus arrives. SMS delivery is coming soon.',
    'parentAlertsOn':
        'Parent alerts on — a notification fires on this phone when the bus arrives.',
    'parentAlertsOff': 'Parent alerts off.',
    'sosActiveBanner': 'SOS alert active — tap to view',
    'sosEmergency': 'SOS — Emergency',
    'myBusPass': 'My bus pass',
    'noPassYet':
        'No pass yet — set one up to keep your semester fee record on this device.',
    'passActiveDaysLeft': '{semester} • Active, {days} day left',
    'passActiveDaysLeftPlural': '{semester} • Active, {days} days left',
    'passStatusLine': '{semester} • {status}',
    'transportOffice': 'Transport office',
    'transportOfficeEmpty':
        'Manage buses, drivers and students for the transport office.',
    'officeCounts': '{buses} • {drivers} • {students}',
    'driverMode': 'Driver mode',
    'driverModeEmpty': 'Mark students boarded with a tap or a QR scan.',
    'studentsBoardedTodaySingular': '1 student boarded today',
    'studentsBoardedTodayPlural': '{n} students boarded today',
    'liveMap': 'Live map',
    'gpsChecking': 'Checking GPS…',
    'gpsAvailable': 'GPS available — see your bus on the map.',
    'gpsUnavailable':
        'GPS unavailable — turn on location to see your bus on the map.',
    'announcements': 'Announcements',
    'noAnnouncements': 'No announcements yet',
    'unreadAnnouncements': '{n} unread — latest: {title}',
    'allCaughtUp': 'All caught up — latest: {title}',
    'scanTicketConductor': 'Scan ticket (conductor)',
    'todaysRoutes': "Today's routes",
    'sampleRoutesNote':
        "Sample routes, marked Sample. Predicted delays come from each route's recent history.",
    'routesWithCustomNote':
        "Your transport office routes are shown with the sample routes, which are marked Sample. Predicted delays come from each route's recent history.",
    'noTripsRecorded':
        'No trips recorded on this device yet — predictions use the sample history for now.',
    'tripsRecordedSingular':
        '1 trip recorded on this device — predictions learn from it.',
    'tripsRecordedPlural':
        '{n} trips recorded on this device — predictions learn from them.',
    'departs': 'Departs {label}',
    'predictionFromRecorded': 'Prediction from trips recorded on this device.',
    'showMyTicket': 'Show my ticket',
    'startTrip': 'Start trip',
    'onTime': 'On time',
    'onTimeAbout': 'On time (about {n} min late)',
    'delayedAbout': 'Delayed about {n} min',
    'liveTrip': 'Live trip — {route}',
    // SOS.
    'sosRaiseTitle': 'Raise an SOS alert?',
    'sosRaiseBody':
        'This records an emergency alert on this phone. Only send one in a real emergency.',
    'sosWhatHappening': 'What is happening?',
    'sosRouteOptional': 'Route (optional)',
    'sosNoRouteSelected': 'No route selected',
    'sosYourNameOptional': 'Your name (optional)',
    'sosNameHint': 'Student',
    'sosNoteOptional': 'Note (optional)',
    'sosNoteHint': 'e.g. Bus stopped near the main gate',
    'sosSend': 'Send SOS alert',
    'sosRaisedSnack': 'SOS alert raised — recorded on this phone.',
    'sosResolvedSnack': 'SOS alert resolved.',
    'sosCancelTitle': 'Cancel SOS alert?',
    'sosCancelBody':
        'The {reason} alert raised at {time} will be marked cancelled. Only cancel a false alarm.',
    'sosKeepAlert': 'Keep alert',
    'sosYesCancel': 'Yes, cancel',
    'sosActive': 'SOS alert active',
    'sosCancelAlert': 'Cancel alert',
    'sosResolve': 'Resolve',
    'sosAlertHistory': 'Alert history',
    'sosNoAlerts': 'No SOS alerts yet.',
    'sosTapOnlyReal':
        'Tap SOS only in a real emergency. The alert is recorded on this device and shown as a notification here. Sending it to the university or a parent\'s own phone needs a backend — roadmap.',
    'sosNoRouteTime': 'No route selected • {time}',
    'sosLocationUnavailable': 'Location unavailable',
    'sosDefaultStudentName': 'Student',
    'sosNotificationTitle': 'SOS emergency alert',
    'sosMessage': 'SOS alert — {reason} — {name} {where}. {location}.',
    'sosMessageWhereTime': 'at {time}',
    'sosMessageWhereRoute': 'on {route} at {time}',
    'sosReasonAccident': 'Accident',
    'sosReasonBreakdown': 'Bus breakdown',
    'sosReasonMedical': 'Medical',
    'sosReasonHarassment': 'Harassment',
    'sosReasonOther': 'Other',
    'sosStatusActive': 'Active',
    'sosStatusResolved': 'Resolved',
    'sosStatusCancelled': 'Cancelled',
    // Parent alerts.
    'arrivalAlert':
        'Your child has arrived safely at {stop} on {route} at {time}.',
    'delayAlert': "Your child's bus on {route} is delayed about {minutes} min.",
    'notificationSafeArrivalTitle': 'Safe arrival',
    'notificationChannelDesc':
        'Notifies the parent when the student arrives safely',
    // Admin dashboard.
    'reports': 'Reports',
    'postAnnouncement': 'Post announcement',
    'addBus': 'Add bus',
    'addDriver': 'Add driver',
    'addStudent': 'Add student',
    'announcementPosted': 'Announcement posted',
    'recordsStayOnDevice': 'Records stay on this device',
    'recordsStaySubtitle':
        'No account or backend yet — multi-device sync is coming soon.',
    'routesSampleNote':
        'Routes you add are saved for your university and shown to assigned students.',
    'addRoute': 'Add route',
    'editRouteTitle': 'Edit route',
    'editTooltip': 'Edit {label}',
    'sampleRouteLabel': 'Sample',
    'customRouteLabel': 'Your route',
    'routeNameField': 'Route name',
    'routeNameHint': 'e.g. Route D',
    'routeFromField': 'From',
    'routeFromHint': 'e.g. Hostel Gate',
    'routeToField': 'To',
    'routeToHint': 'e.g. Main Campus',
    'departureTimeField': 'Departure time',
    'routeNameTooLong': 'Route name must be {n} characters or fewer',
    'routePlaceTooLong': '{label} must be {n} characters or fewer',
    'newRouteHistoryNote':
        'A new route has no trip history yet, so it shows as on time until trips on it are recorded on this device.',
    'routeAdded': 'Route added',
    'routeUpdated': 'Route saved',
    'routeDeleted': 'Route deleted',
    'studentsOnRouteSingular': '1 student • Departs {departure}',
    'studentsOnRoutePlural': '{n} students • Departs {departure}',
    'noBusesYet':
        'No buses yet — the transport office adds them with the Add button.',
    'noDriversYet':
        'No drivers yet — the transport office adds them with the Add button.',
    'noStudentsYet':
        'No students yet — the transport office adds them with the Add button.',
    'capacityRoute': 'Capacity {capacity} • {route}',
    'licenceBus': 'Licence {licence} • {bus}',
    'deleteTooltip': 'Delete {label}',
    'brandingTapToEdit': '{tagline} — Tap to edit branding',
    'busStatusActive': 'Active',
    'busStatusInactive': 'Inactive',
    'feePaid': 'Paid',
    'feeUnpaidLabel': 'Unpaid',
    // Admin entry sheet.
    'addBusTitle': 'Add bus',
    'editBusTitle': 'Edit bus',
    'addDriverTitle': 'Add driver',
    'editDriverTitle': 'Edit driver',
    'addStudentTitle': 'Add student',
    'editStudentTitle': 'Edit student',
    'plateNumber': 'Plate number',
    'capacitySeats': 'Capacity (seats)',
    'capacityMustBeNumber': 'Capacity must be a number',
    'capacityMustBeMoreThanZero': 'Capacity must be more than 0',
    'active': 'Active',
    'inactiveBusesNote': 'Inactive buses stay listed but are out of service.',
    'licenceNumber': 'Licence number',
    'assignedBus': 'Assigned bus',
    'studentIdHint': 'Student ID (e.g. CMS number)',
    'passSerialOptional': 'Pass serial (optional)',
    'passSerialHint': "SRP-483920 — from the student's digital bus pass",
    'semesterFeePaid': 'Semester fee paid',
    'markPaidNote':
        'Mark paid only after the office has confirmed the payment.',
    'fixFields': 'Please fix the highlighted fields.',
    'pickRoute': 'Please pick a route.',
    // Admin reports.
    'shareReportCsv': 'Share report as CSV',
    'shareFailed': 'Could not share the report on this device.',
    'boardings': 'Boardings',
    'studentsBoarded': 'Students boarded',
    'onTimePercent': 'On-time',
    'avgDelay': 'Avg delay',
    'reportsStayOnDevice': 'Reports stay on this device',
    'reportsStaySubtitle':
        'Built from the boarding records and trips saved on this phone — sharing a report across phones needs a backend and is coming soon.',
    'attendanceByRoute': 'Attendance by route',
    'noBoardingRecords':
        'No boarding records yet — mark attendance in driver mode and it appears here.',
    'delaysByRoute': 'Delays by route',
    'noTripsRecordedReports':
        'No trips recorded yet — complete a trip from live tracking and it appears here.',
    'zeroStudentsEnrolled': '0 students enrolled',
    'noStudentsEnrolledRoute': 'No students enrolled on this route yet',
    'attendancePercentLine': '{unique} / {enrolled} students ({percent}%)',
    'boardingsLine': 'Boardings: {n}',
    'qrManualLine': 'QR scans: {scans} · Manual: {manual}',
    'tripsOnTimeLine': 'Trips: {trips} • On time: {onTime}',
    'avgWorstDelayLine': 'Avg delay: {avg} • Worst delay: {worst}',
    'avgDelayValue': '{value} min',
    'worstDelayValue': '{value} min',
    'onTimePercentValue': '{value}%',
    // Announcements.
    'markAllRead': 'Mark all read',
    'noAnnouncementsFeed':
        'No announcements yet — the transport office posts delay alerts and notices here.',
    'deleteAnnouncementTitle': 'Delete this announcement?',
    'announcementKindGeneral': 'General notice',
    'announcementKindDelay': 'Delay alert',
    'announcementKindRouteChange': 'Route change',
    'announcementKindUrgent': 'Urgent alert',
    'postAnnouncementTitle': 'Post an announcement',
    'titleField': 'Title',
    'titleHint': 'e.g. Route A delayed 15 minutes',
    'titleRequired': 'Add a title so students know what this is about.',
    'messageField': 'Message',
    'messageHint': 'What should students know?',
    'messageRequired': 'Add the message itself.',
    'typeField': 'Type',
    'allRoutes': 'All routes',
    // Driver mode.
    'boardedOfTotal': '{boarded} of {total} boarded',
    'noRoutesAvailable': 'No routes available.',
    'scanPassQr': 'Scan pass QR',
    'noStudentsForRoute':
        'No students recorded for {route} yet. Add students in the Transport office dashboard first — this list only shows students the office has recorded.',
    'attendanceOnDeviceOnly': 'Attendance is recorded on this device only.',
    'boardedAt': 'Boarded {time}',
    'board': 'Board',
    'removeBoardingTitle': 'Remove boarding?',
    'removeBoardingBody':
        '{name} was marked boarded at {time}. Remove the record?',
    // Driver scan.
    'scanBoardingTitle': 'Scan boarding — {route}',
    'cameraUnavailableStudent':
        'Camera unavailable — enter the student ID or pass serial below instead.',
    'pointCameraStudent':
        "Point the camera at the student's pass QR code, or type their student ID or pass serial:",
    'studentIdOrPassSerial': 'Student ID or pass serial',
    'studentIdOrPassHint': 'F24-BSSE-0068 or SRP-483920',
    'scanAnother': 'Scan another',
    'boardedAtResult': '{name} boarded at {time}.',
    'alreadyBoarded': '{name} already boarded today.',
    'alreadyBoardedAt': '{name} already boarded today at {time}.',
    'wrongRoute':
        '{name} is on {route}, not {currentRoute} — check the route and scan again.',
    'notRecognised':
        'Not recognised — mark the student manually from the list.',
    'anotherRoute': 'another route',
    // University branding.
    'universityBranding': 'University branding',
    'brandingIntro':
        'Set your university name, tagline and brand colour. The name shows on the home screen, the admin dashboard, the digital bus pass and the report CSVs.',
    'universityName': 'University name',
    'taglineHint': 'Tagline (e.g. campus name)',
    'brandColour': 'Brand colour',
    'resetBrandingTitle': 'Reset university branding?',
    'resetBrandingBody':
        'This restores the default profile — Riphah International University, Sahiwal Campus — and clears the branding saved on this phone.',
    'brandingSaved': 'University branding saved',
    'brandingReset': 'University branding reset to the default',
    'enterUniversityName': 'Enter a university name',
    'universityNameTooLong': 'University name must be 80 characters or fewer',
    'brandColorTeal': 'Teal',
    'brandColorNavy': 'Navy',
    'brandColorGreen': 'Green',
    'brandColorMaroon': 'Maroon',
    'brandColorPlum': 'Plum',
    // Bus pass.
    'setupPassIntro':
        'Issue a semester bus pass for a student after fee verification.',
    'busRouteField': 'Bus route',
    'semesterField': 'Semester (e.g. Fall 2026)',
    'semesterFeeField': 'Semester fee (Rs.)',
    'feeStartsSample':
        'Enter the fee the student actually paid, as verified by the office.',
    'fillNameIdSemester': 'Fill in your name, student ID and semester.',
    'enterSemesterFee': 'Enter the semester fee in rupees.',
    'pickYourRoute': 'Pick your bus route.',
    'createMyBusPass': 'Issue pass',
    'showCodeConductor': 'Show this code to the conductor. It works offline.',
    'removeBusPassTitle': 'Remove bus pass?',
    'removeBusPassBody':
        'This deletes the pass and its fee record from this device.',
    'removePass': 'Remove pass',
    'passRowStudent': 'Student',
    'passRowStudentId': 'Student ID',
    'passRowRoute': 'Route',
    'passRowSemester': 'Semester',
    'passRowSemesterFee': 'Semester fee',
    'passRowFee': 'Fee',
    'passRowValid': 'Valid',
    'passRowDaysLeft': 'Days left',
    'feeAmount': 'Rs. {amount}',
    'feePaidVia': 'Paid via {method} on {date}',
    'feeUnpaid': 'Unpaid',
    'renewPayFee': 'Renew — pay semester fee',
    'paySemesterFee': 'Pay semester fee',
    'passStatusActive': 'Active',
    'passStatusExpired': 'Expired',
    'passStatusPaid': 'Paid',
    'passStatusFeeUnpaid': 'Fee unpaid',
    'notValidYet': 'Not valid yet',
    'seasonFall': 'Fall',
    'seasonSummer': 'Summer',
    'seasonSpring': 'Spring',
    'paymentMethodCash': 'Cash at transport office',
    'paymentMethodBank': 'Bank transfer',
    'paymentMethodJazzCash': 'JazzCash',
    'paymentMethodEasyPaisa': 'EasyPaisa',
    // Fee payment.
    'amountPaid': 'Amount paid (Rs.)',
    'paidViaField': 'Paid via',
    'recordFeeAsPaid': 'Record fee as paid',
    'enterFeeAmount': 'Enter the fee amount in rupees.',
    'paymentRecordsNote':
        'This records the payment on this device so your pass shows as active. It does not move money — pay the university first, then record it here.',
    'feeRecordedUntil': 'Fee recorded — your pass is active until {date}.',
    'passIssuedByOffice':
        'Your bus pass is issued by the transport office after fee verification. Students cannot create their own pass.',
    'passSamplePreview':
        'Sample preview — this is how your pass will look. It is not valid for boarding.',
    'passSampleWatermark': 'SAMPLE',
    'passStatusSample': 'Sample — not valid',
    'passStatusNotIssued':
        'Not office-issued — ask the transport office to reissue',
    'passLegacyNote':
        'This pass was created on this device before office issuing. It is not valid for boarding — ask the transport office to issue a real pass.',
    'issuePassTitle': 'Issue a bus pass',
    'issuePassIntro':
        'Transport office only. Issue the pass after verifying the student fee.',
    'issuePassButton': 'Issue pass',
    'feePaidToggle': 'Fee paid and verified',
    'receiptNoField': 'Receipt number (optional)',
    'revokePass': 'Revoke pass',
    'revokePassTitle': 'Revoke this pass?',
    'revokePassBody':
        'The pass is deleted from this device and marked revoked. The student will need a new pass from the office.',
    'passIssuedSnack': 'Pass issued: {id}',
    'passSyncSynced': 'Synced to Firestore — conductors can verify it.',
    'passSyncLocal':
        'Saved on this device only. Sign in with Google to sync issued passes.',
    'passSyncFailed':
        'Saved on this device. Firestore sync failed — check connection and rules.',
    'passRowIssuedBy': 'Issued by',
    'passRowReceipt': 'Receipt',
    'passRowSync': 'Sync',
    'transportOfficeIssuer': 'Transport office',
    'scanPassValid': 'VALID PASS — {name}, {route}, valid until {date}',
    'scanPassSample': 'NOT VALID — sample pass, not valid for boarding',
    'scanPassTampered':
        'NOT VALID — QR data was edited or faked (checksum failed)',
    'scanPassExpired': 'NOT VALID — pass expired on {date}',
    'scanPassNotIssued': 'NOT VALID — not issued by the transport office',
    'demoLabel': 'Demo',
    'haveVerificationCode': 'I have a verification code',
    'haveVerificationCodeBody': 'Enter the code the transport office sent you.',
    'verifyDemoOk':
        'Demo code accepted. In real use, sign in with Google first, then this code opens your role.',
    'demoUseTicketCode': 'Demo: fill sample ticket code',
    'demoResetTicket': 'Demo: reset sample ticket (try again)',
    'demoTicketResetDone': 'Sample ticket reset. Scan it again to verify.',
    'verifiedBanner': 'VERIFIED — Allow boarding',
    'verifiedSampleBanner': 'VERIFIED (Demo sample) — Allow boarding',
    'setupAdminName': 'First admin full name',
    'setupAdminEmail': 'First admin email (Google account)',
    'setupAdminNote':
        'This person becomes the workspace owner/admin and sends verification invites to everyone else.',
    'demoParentCodeHint':
        'Demo only: copy this code into the box below to try parent linking.',
    'setupStepUniversity': 'Step 1 of 2 — University',
    'setupStepAdmin': 'Step 2 of 2 — First admin and branding',
    'setupNext': 'Next',
    'setupBack': 'Back',
    'roleTitle': 'Who are you?',
    'roleBody':
        'Choose your role. Real access then needs the verification code from the transport office.',
    'roleAdminSetup': 'Admin / Set up a university',
    'roleAdminSetupBody':
        'First admin creates the university workspace, then invites everyone with codes.',
    'verifyBackToRoles': 'Back to roles',
    'demoGuideTitle': 'Demo guide — try the whole system',
    'demoGuideBody':
        'Tap each step. Demo uses sample data only; real access needs Google sign-in and a verification code.',
    'demoGuideInvite': '1. Admin: verification codes (create a code)',
    'demoGuidePass': '2. Office: issue a bus pass',
    'demoGuideTicket': '3. Office: allot a unique trip ticket',
    'demoGuideStudent': '4. Student: see my ticket + parent code',
    'demoGuideTeacher': '5. Teacher: scan and verify ticket',
    'demoGuideParent': '6. Parent: enter parent code',
    'demoGuideSetup': '7. Admin: set up a university',
    'demoGuideRoute': '8. Student: my route, bus and next stops',
    'demoBanner':
        'Demo — sample data only. Real access needs Google sign-in and a verification code from the transport office.',
    'demoRoleTitle': 'Preview as (Demo)',
    'demoRoleBody':
        'This is a demo preview with sample data. Choosing a role here does not open real records.',
    'verifiedRoleNote':
        'Verified role. Changing role needs a new verification code from the transport office.',
    'enterAnotherCode': 'Enter another code',
    'scanNotVerificationCode':
        'That is a verification code, not a ticket. Enter the ticket ID (TKT-...) or scan the ticket QR code.',
    'verifyTitle': 'Enter verification code',
    'verifyBody':
        'Enter the code from the transport office, issued to your student ID or email. Without it, the real portion stays locked.',
    'verifyCodeField': 'Verification code',
    'verifyIdField': 'Student ID or email it was issued to',
    'verifyButton': 'Verify and open',
    'verifyFillBoth': 'Enter both the code and your student ID or email.',
    'verifyErrorBadFormat':
        'This does not look like a verification code. Admin codes look like HUM-XXXX-XXXX. The university code from setup also works for the first admin.',
    'verifyErrorNotFound':
        'Code not found. It must be a code Admin created for you, on this device or sent to you. Check every letter and try again.',
    'verifyErrorExpired':
        'This code has expired. Ask the transport office for a new one.',
    'verifyErrorUsed': 'This code was already used. Codes work only once.',
    'verifyErrorRevoked': 'This code was revoked by the transport office.',
    'verifyErrorMismatch':
        'This code was issued to a different student ID or email.',
    'verifyErrorOffline':
        'Could not check the code. Check your connection and try again.',
    'verifyBootstrapNote':
        'The first transport-office admin is created by university IT. There is no backdoor code.',
    'verifyDemoInstead': 'Preview the demo instead (sample data)',
    'invitesTitle': 'Verification invites',
    'invitesIntro':
        'Send a single-use code to a student, parent, driver or office member. It expires in 7 days and opens only that role.',
    'invitesDemoNote':
        'Admin (Demo): codes are stored on this device. The person can enter the code here after Google sign-in on this device; a demo code opens a labelled demo preview, not real data.',
    'inviteRoleField': 'Role',
    'inviteIdentifierField': 'Student ID or email',
    'inviteCreateButton': 'Create invite code',
    'inviteFillIdentifier': 'Enter the student ID or email this invite is for.',
    'inviteCreated': 'Invite created: {code}',
    'invitesListTitle': 'Invites',
    'invitesEmpty': 'No invites yet.',
    'adminVerificationCodes': 'Verification codes',
    'adminVerificationCodesBody':
        'Admin only: create, share, revoke and regenerate the codes that open each role. Students, parents, teachers and drivers only enter a code.',
    'inviteExpiryField': 'Code expires in',
    'inviteExpiryDays': '{days} days',
    'inviteFilterAll': 'All',
    'inviteFilterActive': 'Active',
    'inviteFilterUsed': 'Used',
    'inviteFilterExpired': 'Expired',
    'inviteCopyCode': 'Copy code',
    'inviteCodeCopied': 'Code copied.',
    'inviteRegenerate': 'Regenerate',
    'inviteRedeemedBy': 'Redeemed by {who} · {date}',
    'inviteCreatedOn': 'Created {date}',
    'inviteStatusActive': 'Active',
    'inviteStatusRedeemed': 'Redeemed',
    'inviteStatusExpired': 'Expired',
    'inviteStatusRevoked': 'Revoked',
    'inviteExpires': 'Expires {date}',
    'inviteShare': 'Share invite',
    'inviteRevoke': 'Revoke invite',
    'inviteCopied': 'Invite message copied.',
    'roleTeacher': 'Teacher',
    'roleTeacherBody': 'Verify student tickets at boarding',
    'myTicket': 'My ticket',
    'tripTickets': 'Trip tickets',
    'ticketRotatesNote': 'QR refreshes every 30 seconds. Screenshots expire.',
    'ticketNewCodeIn': 'New code in {seconds}s',
    'ticketPaymentPaid': 'Paid — Rs. {amount}',
    'ticketPaymentUnpaid': 'Payment pending — Rs. {amount}',
    'ticketUsed': 'USED / EXPIRED',
    'ticketActive': 'Active',
    'ticketSeat': 'Seat {seat}',
    'ticketNoneYet':
        'No ticket allotted yet. The transport office allots your trip ticket, or book a seat on your route.',
    'ticketAllotTitle': 'Allot trip ticket',
    'ticketAllotButton': 'Allot ticket',
    'ticketAllotted': 'Ticket allotted: {id}',
    'ticketVerifyBoarding': 'Verify / Allow boarding',
    'ticketDeny': 'Deny boarding',
    'ticketVerified': 'Boarding verified. Ticket is now used.',
    'ticketDenied': 'Boarding denied.',
    'scanTicketExpiredScreenshot':
        'EXPIRED SCREENSHOT — QR code is older than 30 seconds. Ask the student to open the live ticket.',
    'scanTicketAlreadyUsed':
        'EXPIRED / ALREADY USED — verified by {by} at {time}',
    'scanTicketDuplicateAlert': 'Ticket scanned again: {name} ({id}) at {time}',
    'scanTicketUnpaidWarning':
        'Payment pending warning: Rs. {amount} not paid.',
    'scanTicketSample':
        'SAMPLE ticket — demo only. Verify once here to try the flow; not valid for real boarding.',
    'scanTicketValid': 'Boarding verified. Ticket is now used.',
    'duplicateAlertsTitle': 'Duplicate scan alerts',
    'myRouteOnly': 'Your route',
    'etaUnavailable': 'ETA unavailable — bus is not sharing live location',
    'etaMinutes': 'ETA about {minutes} min',
    'nextStop': 'Next stop',
    'noAllottedRoute':
        'No route allotted yet. Your route appears here after the transport office allots your trip.',
    'setupTitle': 'Create your university workspace',
    'setupBody':
        'First-run setup for a university deployment. Production mode starts empty with real data only, no demo data. You become the workspace owner/admin, then create routes and invite office, teachers, drivers, students and parents.',
    'setupUniversityName': 'University name',
    'setupCity': 'City',
    'setupCampus': 'Campus',
    'setupBrandColour': 'Brand colour',
    'setupCreateButton': 'Create workspace (production)',
    'setupFillAll': 'Fill university name, city and campus.',
    'setupCreated':
        'Workspace created: {name}. University code: {code}. Share this code with your invite codes. Demo data is now hidden.',
    'setupEntry': 'Set up a university (production)',
    'parentLinkCode': 'Parent link code: {code}',
    'parentLinkNote':
        'Give this code to your parent. It links one parent account to only this student.',
    'parentLinkEnter': 'Enter parent link code from your child ticket/pass',
    'parentLinkButton': 'Link to my child',
    'parentLinkOk': 'Linked. You now see only your child route and ticket.',
    'parentLinkError':
        'Code not accepted: wrong, revoked, or already linked to another parent.',
    'parentLinkRegenerate': 'Regenerate parent code',
    // Live map.
    'locationUnavailableTitle':
        'Location unavailable — turn on location to see your bus on the map',
    'locationPermissionOff': 'Location permission is off for this app.',
    'locationServicesOff': 'Location services are off.',
    'noGpsFixYet': 'No GPS fix yet.',
    'mapScopeNote':
        'The map centres on Sahiwal until your location is found. Buses appear when their driver shares live location for the route and location permission is granted.',
    'youOnTheBus': 'You — on the bus',
    'zoomIn': 'Zoom in',
    'zoomOut': 'Zoom out',
    'centreOnMe': 'Centre on me',
    'followMe': 'Follow me',
    'waitingFirstFix': 'Waiting for the first GPS fix…',
    'gpsFixesTrailSingular': '1 GPS fix on this trip\u2019s trail.',
    'gpsFixesTrailPlural': '{n} GPS fixes on this trip\u2019s trail.',
    // QR ticket.
    'ticketRowJourney': 'Journey',
    'ticketRowDate': 'Date',
    'ticketRowSeat': 'Seat',
    // QR scan.
    'scanTicket': 'Scan ticket',
    'cameraUnavailableTicket':
        'Camera unavailable — enter the ticket code below instead.',
    'pointCameraTicket':
        "Point the camera at the student's QR code, or type the code:",
    'ticketCode': 'Ticket code',
    'ticketCodeHint': 'TKT-000001-XXXXXX',
    'validTicket': 'Valid ticket — {route}, seat {seat}. Marked used.',
    'alreadyUsed': 'Already used — this ticket was scanned before.',
    'unknownCode':
        'Unknown code — no ticket with this code was issued on this phone.',
    'badFormat': 'Not a Humrah ticket code — check the code and try again.',
    // Trip tracking.
    'scheduledDeparture': 'Scheduled departure {label}',
    'gpsLive': 'GPS live — tracking your trip.',
    'gpsDeniedManual':
        'Location permission denied — manual mode: the trip is still recorded, without a location trail.',
    'gpsOffManual':
        'Location permission is off for this app — manual mode: the trip is still recorded, without a location trail.',
    'gpsServicesOffManual':
        'Location services are off — manual mode: the trip is still recorded, without a location trail.',
    'gpsUnavailableManual':
        'GPS unavailable on this device — manual mode: the trip is still recorded, without a location trail.',
    'startingGps': 'Starting GPS…',
    'distanceTravelled': 'Distance travelled',
    'gpsFixes': 'GPS fixes',
    'elapsed': 'Elapsed',
    'iveArrived': "I've arrived",
    'recording': 'Recording…',
    'arrivalNote':
        'Arrival records how late the bus left vs the scheduled departure, so the next delay prediction learns from this trip.',
    'arrivedSafely': 'Arrived safely',
    'arrivedAt': 'Arrived at {label}.',
    'delayRecorded':
        'Delay recorded: {minutes} min late vs the {schedule} schedule.',
    'distanceTravelledSummary':
        'Distance travelled: {distance} over {fixes} GPS fixes.',
    'parentAlertSent': 'Parent alert sent as a notification on this phone.',
    'parentAlertRecorded':
        'Parent alert recorded (notifications need alerts on, and Android/iOS — on web it is recorded in-app).',
    'tagline': 'Smart University Transport',
    'taglineUrdu': 'ہر راستے میں تمہارے ساتھ',
    'navHome': 'Home',
    'navLiveTrack': 'Live Track',
    'navRoutes': 'Routes',
    'navAlerts': 'Alerts',
    'navMore': 'More',
    'continueWithGoogle': 'Continue with Google',
    'continueAsGuest': 'Continue as guest',
    'guestDemoNote': 'Guest mode opens the full university demo on this device',
    'signInTitle': 'University transport, with you on every route',
    'signInBody':
        'Track your bus live, carry a digital pass, and get delay and safety alerts in English and Urdu',
    'googleSetupNotice':
        'Google sign-in activates when the university account is connected. Guest mode works now',
    'signInFailed':
        'Google sign-in could not be completed. Try again, or continue as guest',
    'orSignInWithEmail': 'or sign in with email',
    'emailField': 'Email',
    'emailHint': 'you@example.com',
    'passwordField': 'Password',
    'signInButton': 'Sign in',
    'createAccountButton': 'Create account',
    'noAccountCreate': 'New here? Create account',
    'haveAccountSignIn': 'Already have an account? Sign in',
    'forgotPassword': 'Forgot password?',
    'passwordResetSent':
        'Password reset email sent. Check your inbox and spam folder.',
    'enterEmailForReset': 'Enter your email first, then tap Forgot password.',
    'invalidEmailMessage': 'Enter a valid email address.',
    'passwordTooShort': 'Password must be at least 6 characters.',
    'showPassword': 'Show password',
    'hidePassword': 'Hide password',
    'googleRedirecting': 'Opening Google sign-in. Please wait.',
    'authErrorCancelled':
        'Sign-in was cancelled. Tap Continue with Google and choose your account to finish.',
    'authErrorPopup':
        'The Google sign-in window could not open in this browser. Try again, or sign in with email below.',
    'authErrorUnauthorizedDomain':
        'This website is not yet allowed for sign-in. Please tell the transport office.',
    'authErrorInvalidCredential':
        'Email or password is not correct. Check both and try again.',
    'authErrorUserNotFound':
        'No account was found for this email. Create an account first.',
    'authErrorEmailInUse':
        'An account already exists for this email. Sign in instead.',
    'authErrorAccountExistsDifferent':
        'This email already uses a different sign-in method. Try Continue with Google.',
    'authErrorWeakPassword':
        'Choose a stronger password, at least 6 characters.',
    'authErrorInvalidEmail': 'Enter a valid email address.',
    'authErrorNetwork':
        'No connection to the sign-in service. Check your internet and try again.',
    'authErrorProviderDisabled':
        'Email sign-in is not switched on yet in Firebase. Use Continue with Google, or ask the Admin to enable Email/Password sign-in.',
    'authErrorTooManyRequests':
        'Too many tries. Wait a few minutes, then try again.',
    'authErrorUserDisabled':
        'This account has been disabled. Please contact the transport office.',
    'authErrorNotConfigured':
        'Sign-in is not connected yet. Guest mode works now.',
    'authErrorUnknown':
        'Sign-in could not be completed. Try again, or continue as guest.',
    'signedInAs': 'Signed in as {name}',
    'guestUser': 'Guest',
    'signOut': 'Sign out',
    'backLabel': 'Back',
    'chooseRole': 'Who is using Humrah?',
    'chooseRoleBody':
        'Your role decides which tools open first. You can change it later in More',
    'roleStudent': 'Student',
    'roleStudentBody': 'Routes, live tracking, pass and tickets',
    'roleParent': 'Parent',
    'roleParentBody': 'Live bus position and safe-arrival alerts',
    'roleDriver': 'Driver',
    'roleDriverBody': 'Share live bus location and mark boarding',
    'roleOffice': 'Transport Office',
    'roleOfficeBody': 'Buses, drivers, students, reports and announcements',
    'changeRole': 'Change role',
    'yourRole': 'Your role',
    'dashboardTitle': 'Today on campus',
    'liveNow': 'Live now',
    'nextDepartures': 'Next departures',
    'quickActions': 'Quick actions',
    'boardedToday': 'Boarded today',
    'unreadAlerts': 'Unread alerts',
    'howItWorks': 'How Humrah works',
    'howStep1': 'Choose your route and departure',
    'howStep1Body': 'See the timetable and the expected delay before you leave',
    'howStep2': 'Track the bus live',
    'howStep2Body':
        'Follow the bus on the map and share your own location when you need to',
    'howStep3': 'Board with your pass',
    'howStep3Body':
        'Show the QR pass or ticket. The conductor scans it, even offline',
    'forStudents': 'For students',
    'forStudentsBody':
        'No more guessing at the stop. Live position, delay alerts, digital pass and SOS in one place',
    'forParents': 'For parents',
    'forParentsBody':
        'See the bus on its route and get a safe-arrival alert, in Urdu or English',
    'forUniversity': 'For the university',
    'forUniversityBody':
        'Routes, buses, drivers, students, boarding attendance, delay reports and announcements from one dashboard',
    'searchRoutes': 'Search routes',
    'sampleOnly': 'Sample',
    'yourRoutesOnly': 'Your routes',
    'noRoutesFound': 'No routes match your search',
    'routeDetail': 'Route detail',
    'departureTime': 'Departure',
    'expectedDelay': 'Expected delay',
    'fromLabel': 'From',
    'toLabel': 'To',
    'alertsCentre': 'Alerts centre',
    'noAlerts': 'No alerts right now',
    'noAlertsBody':
        'Delay alerts, announcements and safety notices will appear here',
    'delayAlertTitle': '{route} may be delayed',
    'delayAlertBody': 'Expected delay about {n} minutes based on recent trips',
    'infoSeverity': 'Info',
    'delaySeverity': 'Delay',
    'emergencySeverity': 'Emergency',
    'alertsIntro': 'Announcements, route delays and safety notices in one feed',
    'speed': 'Speed',
    'accuracy': 'GPS accuracy',
    'lastUpdated': 'Last updated',
    'trailDistance': 'Trail distance',
    'shareMyLocation': 'Share my location',
    'shareLocationText': 'My live location on Humrah: {link}',
    'locationCopied': 'Location link copied',
    'liveBuses': 'Live buses',
    'noLiveBuses': 'No buses are sharing live location right now',
    'busSharingNote':
        'Bus sharing activates with the university account. Your own GPS tracking works now',
    'startSharingBus': 'Start sharing this bus',
    'stopSharingBus': 'Stop sharing',
    'sharingBusFor': 'Sharing live location for {route}',
    'chooseRouteToShare': 'Choose a route to share',
    'driverNameLabel': 'Driver name',
    'staleBus': 'Last seen {n} min ago',
    'liveBusFresh': 'Live, updated {n} sec ago',
    'updatedJustNow': 'Updated just now',
    'metres': 'm',
    'km': 'km',
    'kmh': 'km/h',
    'aboutHumrah': 'About Humrah',
    'safetyPrivacy': 'Safety and privacy',
    'helpFaq': 'Help and FAQ',
    'contactOffice': 'Contact Transport Office',
    'moreTitle': 'More',
    'aboutBody':
        'Humrah (ہمراہ) is smart transport for Pakistani universities. It brings live bus tracking when a driver shares location, delay estimates from the schedule and recorded trips, digital semester passes, offline QR tickets, boarding attendance, SOS alerts, announcements and admin reports together in English and Urdu',
    'aboutBenefitsTitle': 'What a university gets',
    'aboutBenefit1':
        'Students stop waiting blind at stops, because the expected delay is visible and the bus position shows when the driver shares it',
    'aboutBenefit2':
        'Parents can follow the route when the driver shares location, and safe-arrival alerts are recorded on the device',
    'aboutBenefit3':
        'The transport office manages routes, buses, drivers and students, and exports attendance and delay reports as CSV',
    'aboutBenefit4':
        'Every university can brand the app with its own name, tagline and colour',
    'pilotTitle': 'Pilot programme',
    'pilotBody':
        'Humrah is ready for a one-semester pilot with a university transport office. To start a pilot, contact the developer through the Transport Office page with your routes and bus count',
    'safetyBody':
        'Location is used only while you track a trip or share a bus. SOS records the position at the moment you raise it, when GPS is available. Guest data stays on this device. When the university account is connected, live bus positions are shared so students on that route can see the bus',
    'privacyBody':
        'Humrah does not sell personal data. Sign-in uses Google only to identify your account. You can sign out at any time from the More page',
    'faqQ1': 'Does Humrah work without internet?',
    'faqA1':
        'Passes, QR tickets, routes and recorded trips work offline on the device. Live bus sharing and Google sign-in need internet',
    'faqQ2': 'Why can I not see my bus live?',
    'faqA2':
        'A bus appears when its driver or the transport office starts sharing its location for that route, with location permission granted and internet available. The Live Track map always opens; your own position shows once permission is granted and a GPS fix is found',
    'faqQ3': 'How does the delay prediction work?',
    'faqA3':
        'The estimate comes from the scheduled departure and delays from trips recorded on the device and driver reports. Routes with no recorded trips use the sample history and say so. A delay badge only shows near the departure time',
    'faqQ4': 'Can parents use Humrah in Urdu?',
    'faqA4':
        'Yes. Switch between English and Urdu from the More page. The whole layout mirrors for Urdu',
    'contactBody':
        'For route changes, bus timings or a lost item, contact your university transport office. Students at Riphah International University, Sahiwal Campus can visit the transport office on campus during office hours',
    'contactHoursTitle': 'Transport office hours',
    'contactHoursBody':
        'Monday to Friday during university office hours. Visit the transport office on campus for route changes, bus timings and lost items',
    'contactDetailsNote':
        'Phone and email are added by your university when it adopts Humrah, so no number is shown here until then',
    'versionLabel': 'Version 0.14.3',
    'back': 'Back',
    'close': 'Close',
    'installApp': 'Install app',
    'installAppTitle': 'Install Humrah on your phone',
    'installAppBody':
        'Install Humrah like a normal app, with its own icon on your home screen. It opens full screen and keeps working with your same account.',
    'installChromeTitle': 'Android (Chrome)',
    'installChromeBody':
        'Tap the three-dot menu at the top right of Chrome, then tap "Install app" (or "Add to Home screen") and confirm Install.',
    'installIphoneTitle': 'iPhone (Safari)',
    'installIphoneBody':
        'Tap the Share button at the bottom of Safari, scroll down and tap "Add to Home Screen", then tap Add.',
    'roleGateOfficeTitle': 'This area is for the transport office',
    'roleGateDriverTitle': 'This area is for drivers and the transport office',
    'roleGateBody':
        'Your current role does not open this area. Change your role in More if this is wrong',
    'shareLiveLocation': 'Share live location',
    'sharingNeedsSignIn':
        'Sharing live location needs Google sign-in, so students can trust the bus position. Guests can watch live buses but cannot share',
    'signInToShare': 'Sign in with Google to share',
    'lastSentAt': 'Last sent {time}',
    'sharingWaitingGps': 'Sharing is on. Waiting for the first GPS fix',
    'sharingLocationOff':
        'Location permission is off, so this bus cannot be shared yet. Turn on location and try again',
    'shareNeedsLocation':
        'Share my location becomes available once your location is found',
    'scheduledAt': 'Scheduled {label}',
    'sampleTicket': 'Sample ticket',
    'sampleTicketNote':
        'This is a demo ticket for the university demo. It is not a paid booking',
    'emergencyNumbers': 'Emergency numbers in Pakistan',
    'emergencyRescue': 'Rescue 1122',
    'emergencyPolice': 'Police 15',
    'emergencyEdhi': 'Edhi 115',
    'tapToCall': 'Tap to call',
    'stopsLabel': 'Stops',
    'driverAndBus': 'Driver and bus',
    'driverAssignedByOffice': 'Driver assigned by transport office',
    'enterCodeManually': 'Enter the code manually',
    'openAnnouncements': 'Announcements',
    'myProfile': 'My profile',
    'registerTitle': 'Create your account',
    'fullNameField': 'Full name',
    'nameRequired': 'Enter your full name',
    'cnicField': 'CNIC / ID (optional)',
    'cnicHint': 'Format: XXXXX-XXXXXXX-X (13 digits)',
    'cnicInvalid': 'Enter a valid CNIC, for example 35202-1234567-1',
    'confirmPasswordField': 'Confirm password',
    'passwordsDoNotMatch': 'Passwords do not match',
    'dontHaveAccount': 'Don\'t have an account?',
    'registerLink': 'Register',
    'alreadyHaveAccount': 'Already have an account?',
    'signInLink': 'Sign in',
    'orDivider': 'or',
    'tripsTitle': 'Trips',
    'myTrip': 'My trip',
    'createTrip': 'Create trip',
    'editTrip': 'Edit trip',
    'saveTrip': 'Save trip',
    'cancelTrip': 'Cancel trip',
    'completeTrip': 'Mark completed',
    'tripDestination': 'Destination',
    'tripPurpose': 'Purpose',
    'tripDate': 'Trip date',
    'returnTime': 'Return time',
    'tripRouteName': 'Route name',
    'tripFrom': 'From',
    'tripTo': 'To',
    'tripStops': 'Stops (comma separated)',
    'tripBus': 'Bus number',
    'assignPerson': 'Assign person to this trip',
    'personName': 'Person name',
    'personIdOrEmail': 'Student ID or email',
    'assignAndCode': 'Assign and generate code',
    'tripCodes': 'Trip codes',
    'assignedPeople': 'Assigned people',
    'noTripsYet': 'No trips yet',
    'noTripsBody':
        'Trips created by the transport office will appear here. Each trip has its own bus, driver, teachers, students and codes.',
    'tripActive': 'Active',
    'tripCancelled': 'Cancelled',
    'tripCompleted': 'Completed',
    'removeAssignment': 'Remove',
    'regenerateCode': 'New code',
    'revokeCode': 'Revoke code',
    'codeRevoked': 'Code revoked',
    'parentCodeForStudent': 'Parent code for this student',
    'wrongTripTicket':
        'This ticket belongs to a different trip. It cannot be verified here.',
    'shareTripLocation': 'Share live location for this trip',
    'verifyTripTickets': 'Verify tickets for this trip',
    'viewMyTicket': 'View my ticket',
    'tripSaved': 'Trip saved',
    'personAssigned': 'Person assigned. Code generated.',
    'seatField': 'Seat',
    'paymentAmountField': 'Payment (Rs.)',
    'feePaidField': 'Fee paid',
    'codeStatusActive': 'Active',
    'codeStatusRedeemed': 'Redeemed',
    'codeStatusRevoked': 'Revoked',
    'adminTripsBody':
        'Create a trip, assign its driver, teachers and students, and give each person their own code for that trip only.',
    'yourTripBody':
        'You are assigned to this trip. Only this trip, its bus and its people are visible to you.',
    'fillTripFields': 'Fill destination, route, from, to and bus number.',
    'fillPersonFields': 'Fill the person name and student ID or email.',
  };

  static const Map<String, String> _ur = <String, String>{
    'appName': 'ہمراہ',
    'cancel': 'منسوخ کریں',
    'delete': 'حذف کریں',
    'deleteTitle': '{label} حذف کریں؟',
    'cannotUndo': 'یہ واپس نہیں ہو سکتا۔',
    'keep': 'رکھیں',
    'keepIt': 'رہنے دیں',
    'saveChanges': 'تبدیلیاں محفوظ کریں',
    'add': 'شامل کریں',
    'edit': 'ترمیم کریں',
    'done': 'ہو گیا',
    'remove': 'ہٹائیں',
    'tryAgain': 'دوبارہ کوشش کریں',
    'check': 'چیک کریں',
    'post': 'پوسٹ کریں',
    'reset': 'ری سیٹ کریں',
    'resetToDefault': 'پہلے جیسا کریں',
    'saveBranding': 'برانڈنگ محفوظ کریں',
    'language': 'زبان',
    'justNow': 'ابھی ابھی',
    'yesterday': 'کل',
    'today': 'آج',
    'last7Days': 'پچھلے 7 دن',
    'allTime': 'اب تک',
    'noRoute': 'کوئی روٹ نہیں',
    'noBus': 'کوئی بس نہیں',
    'route': 'روٹ',
    'students': 'طلبہ',
    'buses': 'بسیں',
    'drivers': 'ڈرائیور',
    'routes': 'روٹس',
    'name': 'نام',
    'phone': 'فون',
    'fullName': 'پورا نام',
    'am': 'صبح',
    'pm': 'شام',
    'minutesAgo': '{n} منٹ پہلے',
    'minutesAgoOne': '1 منٹ پہلے',
    'hoursAgo': '{n} گھنٹے پہلے',
    'hoursAgoOne': '1 گھنٹہ پہلے',
    'busSingular': '1 بس',
    'busPlural': '{n} بسیں',
    'driverSingular': '1 ڈرائیور',
    'driverPlural': '{n} ڈرائیور',
    'studentSingular': '1 طالب علم',
    'studentPlural': '{n} طلبہ',
    'requiredField': '{label} ضروری ہے',
    // Home screen.
    'parentAlertsTitle': 'والدین کے لیے محفوظ آمد کی اطلاع',
    'parentAlertsSubtitle':
        'بس پہنچنے پر اس فون پر اطلاع آئے گی۔ ایس ایم ایس کے ذریعے اطلاع جلد آ رہی ہے۔',
    'parentAlertsOn':
        'والدین کی اطلاع آن ہے — بس پہنچنے پر اس فون پر اطلاع آئے گی۔',
    'parentAlertsOff': 'والدین کی اطلاع بند ہے۔',
    'sosActiveBanner': 'ایس او ایس الرٹ فعال ہے — دیکھنے کے لیے ٹیپ کریں',
    'sosEmergency': 'SOS — ہنگامی صورتحال',
    'myBusPass': 'میرا بس پاس',
    'noPassYet':
        'ابھی کوئی پاس نہیں ہے — سمسٹر فیس کا ریکارڈ اس فون پر رکھنے کے لیے پاس بنائیں۔',
    'passActiveDaysLeft': '{semester} • فعال، {days} دن باقی',
    'passActiveDaysLeftPlural': '{semester} • فعال، {days} دن باقی',
    'passStatusLine': '{semester} • {status}',
    'transportOffice': 'ٹرانسپورٹ آفس',
    'transportOfficeEmpty':
        'ٹرانسپورٹ آفس کے لیے بسوں، ڈرائیوروں اور طلبہ کا انتظام کریں۔',
    'officeCounts': '{buses} • {drivers} • {students}',
    'driverMode': 'ڈرائیور موڈ',
    'driverModeEmpty':
        'تھپتھپا کر یا کیو آر اسکین کر کے طلبہ کے سوار ہونے کی نشاندہی کریں۔',
    'studentsBoardedTodaySingular': 'آج 1 طالب علم سوار ہوا',
    'studentsBoardedTodayPlural': 'آج {n} طلبہ سوار ہوئے',
    'liveMap': 'براہ راست نقشہ',
    'gpsChecking': 'جی پی ایس چیک ہو رہا ہے…',
    'gpsAvailable': 'جی پی ایس دستیاب ہے — اپنی بس نقشے پر دیکھیں۔',
    'gpsUnavailable':
        'جی پی ایس دستیاب نہیں ہے — اپنی بس نقشے پر دیکھنے کے لیے لوکیشن آن کریں۔',
    'announcements': 'اعلانات',
    'noAnnouncements': 'ابھی کوئی اعلان نہیں ہے',
    'unreadAnnouncements': '{n} نہ پڑھے گئے — تازہ ترین: {title}',
    'allCaughtUp': 'سب پڑھ لیا گیا — تازہ ترین: {title}',
    'scanTicketConductor': 'ٹکٹ اسکین کریں (کنڈکٹر)',
    'todaysRoutes': 'آج کے روٹس',
    'sampleRoutesNote':
        'نمونہ روٹس، جن پر نمونہ لکھا ہے۔ متوقع تاخیر ہر روٹ کی حالیہ تاریخ سے آتی ہے۔',
    'routesWithCustomNote':
        'آپ کے ٹرانسپورٹ آفس کے روٹس نمونہ روٹس کے ساتھ دکھائے گئے ہیں، جن پر نمونہ لکھا ہے۔ متوقع تاخیر ہر روٹ کی حالیہ تاریخ سے آتی ہے۔',
    'noTripsRecorded':
        'اس آلے پر ابھی کوئی سفر ریکارڈ نہیں ہوا — پیش گوئیاں فی الحال نمونہ تاریخ استعمال کرتی ہیں۔',
    'tripsRecordedSingular':
        'اس آلے پر 1 سفر ریکارڈ ہوا — پیش گوئیاں اس سے سیکھتی ہیں۔',
    'tripsRecordedPlural':
        'اس آلے پر {n} سفر ریکارڈ ہوئے — پیش گوئیاں ان سے سیکھتی ہیں۔',
    'departs': 'روانگی {label}',
    'predictionFromRecorded': 'پیش گوئی اس آلے پر ریکارڈ شدہ سفروں سے ہے۔',
    'showMyTicket': 'میرا ٹکٹ دکھائیں',
    'startTrip': 'سفر شروع کریں',
    'onTime': 'وقت پر',
    'onTimeAbout': 'وقت پر (تقریباً {n} منٹ دیر)',
    'delayedAbout': 'تقریباً {n} منٹ دیر',
    'liveTrip': 'براہ راست سفر — {route}',
    // SOS.
    'sosRaiseTitle': 'ایس او ایس الرٹ بھیجیں؟',
    'sosRaiseBody':
        'یہ اس فون پر ہنگامی الرٹ ریکارڈ کرتا ہے۔ صرف حقیقی ہنگامی صورتحال میں بھیجیں۔',
    'sosWhatHappening': 'کیا ہو رہا ہے؟',
    'sosRouteOptional': 'روٹ (اختیاری)',
    'sosNoRouteSelected': 'کوئی روٹ منتخب نہیں',
    'sosYourNameOptional': 'آپ کا نام (اختیاری)',
    'sosNameHint': 'طالب علم',
    'sosNoteOptional': 'نوٹ (اختیاری)',
    'sosNoteHint': 'مثلاً بس مرکزی دروازے کے قریب رک گئی ہے',
    'sosSend': 'ایس او ایس الرٹ بھیجیں',
    'sosRaisedSnack': 'ایس او ایس الرٹ بھیج دیا گیا — اس فون پر ریکارڈ ہو گیا۔',
    'sosResolvedSnack': 'ایس او ایس الرٹ حل ہو گیا۔',
    'sosCancelTitle': 'ایس او ایس الرٹ منسوخ کریں؟',
    'sosCancelBody':
        '{time} پر بھیجا گیا {reason} الرٹ منسوخ کر دیا جائے گا۔ صرف غلط الرٹ ہی منسوخ کریں۔',
    'sosKeepAlert': 'الرٹ رہنے دیں',
    'sosYesCancel': 'جی ہاں، منسوخ کریں',
    'sosActive': 'ایس او ایس الرٹ فعال ہے',
    'sosCancelAlert': 'الرٹ منسوخ کریں',
    'sosResolve': 'حل کریں',
    'sosAlertHistory': 'الرٹ کی تاریخ',
    'sosNoAlerts': 'ابھی کوئی ایس او ایس الرٹ نہیں ہے۔',
    'sosTapOnlyReal':
        'ایس او ایس صرف حقیقی ہنگامی صورتحال میں دبائیں۔ الرٹ اس آلے پر ریکارڈ ہوتا ہے اور یہاں اطلاع کے طور پر دکھایا جاتا ہے۔ اسے یونیورسٹی یا والدین کے اپنے فون تک پہنچانے کے لیے بیک اینڈ درکار ہے — یہ مستقبل کا کام ہے۔',
    'sosNoRouteTime': 'کوئی روٹ منتخب نہیں • {time}',
    'sosLocationUnavailable': 'مقام دستیاب نہیں',
    'sosDefaultStudentName': 'طالب علم',
    'sosNotificationTitle': 'ایس او ایس ہنگامی الرٹ',
    'sosMessage': 'ایس او ایس الرٹ — {reason} — {name}، {where}۔ {location}۔',
    'sosMessageWhereTime': '{time} بجے',
    'sosMessageWhereRoute': '{route} پر {time} بجے',
    'sosReasonAccident': 'حادثہ',
    'sosReasonBreakdown': 'بس خراب ہو گئی',
    'sosReasonMedical': 'طبی',
    'sosReasonHarassment': 'ہراسانی',
    'sosReasonOther': 'دیگر',
    'sosStatusActive': 'فعال',
    'sosStatusResolved': 'حل شدہ',
    'sosStatusCancelled': 'منسوخ شدہ',
    // Parent alerts.
    'arrivalAlert':
        'آپ کا بچہ {time} بجے {route} پر {stop} بحفاظت پہنچ گیا ہے۔',
    'delayAlert': 'آپ کے بچے کی بس {route} پر تقریباً {minutes} منٹ دیر سے ہے۔',
    'notificationSafeArrivalTitle': 'بحفاظت آمد',
    'notificationChannelDesc':
        'طالب علم کے بحفاظت پہنچنے پر والدین کو اطلاع دیتا ہے',
    // Admin dashboard.
    'reports': 'رپورٹس',
    'postAnnouncement': 'اعلان پوسٹ کریں',
    'addBus': 'بس شامل کریں',
    'addDriver': 'ڈرائیور شامل کریں',
    'addStudent': 'طالب علم شامل کریں',
    'announcementPosted': 'اعلان پوسٹ کر دیا گیا',
    'recordsStayOnDevice': 'ریکارڈ اسی آلے پر رہتے ہیں',
    'recordsStaySubtitle':
        'ابھی کوئی اکاؤنٹ یا بیک اینڈ نہیں ہے — کئی آلات پر ہم آہنگی جلد آ رہی ہے۔',
    'routesSampleNote':
        'نمونہ روٹس پر نمونہ لکھا ہے اور انہیں بدلا نہیں جا سکتا۔ جو روٹس آپ شامل کریں گے وہ صرف اسی آلے پر محفوظ ہوں گے۔',
    'addRoute': 'روٹ شامل کریں',
    'editRouteTitle': 'روٹ میں ترمیم کریں',
    'editTooltip': '{label} میں ترمیم کریں',
    'sampleRouteLabel': 'نمونہ',
    'customRouteLabel': 'آپ کا روٹ',
    'routeNameField': 'روٹ کا نام',
    'routeNameHint': 'مثلاً روٹ ڈی',
    'routeFromField': 'کہاں سے',
    'routeFromHint': 'مثلاً ہاسٹل گیٹ',
    'routeToField': 'کہاں تک',
    'routeToHint': 'مثلاً مین کیمپس',
    'departureTimeField': 'روانگی کا وقت',
    'routeNameTooLong': 'روٹ کا نام {n} حروف یا اس سے کم ہونا چاہیے',
    'routePlaceTooLong': '{label} {n} حروف یا اس سے کم ہونا چاہیے',
    'newRouteHistoryNote':
        'نئے روٹ کی ابھی کوئی سفری تاریخ نہیں ہے، اس لیے یہ وقت پر دکھایا جائے گا جب تک اس پر سفر اس آلے پر ریکارڈ نہ ہوں۔',
    'routeAdded': 'روٹ شامل کر دیا گیا',
    'routeUpdated': 'روٹ محفوظ کر دیا گیا',
    'routeDeleted': 'روٹ حذف کر دیا گیا',
    'studentsOnRouteSingular': '1 طالب علم • روانگی {departure}',
    'studentsOnRoutePlural': '{n} طلبہ • روانگی {departure}',
    'noBusesYet':
        'ابھی کوئی بس نہیں ہے — ٹرانسپورٹ آفس شامل کریں بٹن سے بسیں شامل کرتا ہے۔',
    'noDriversYet':
        'ابھی کوئی ڈرائیور نہیں ہے — ٹرانسپورٹ آفس شامل کریں بٹن سے ڈرائیور شامل کرتا ہے۔',
    'noStudentsYet':
        'ابھی کوئی طالب علم نہیں ہے — ٹرانسپورٹ آفس شامل کریں بٹن سے طلبہ شامل کرتا ہے۔',
    'capacityRoute': 'گنجائش {capacity} • {route}',
    'licenceBus': 'لائسنس {licence} • {bus}',
    'deleteTooltip': '{label} حذف کریں',
    'brandingTapToEdit': '{tagline} — برانڈنگ بدلنے کے لیے ٹیپ کریں',
    'busStatusActive': 'فعال',
    'busStatusInactive': 'غیر فعال',
    'feePaid': 'ادا شدہ',
    'feeUnpaidLabel': 'ادا نہیں ہوا',
    // Admin entry sheet.
    'addBusTitle': 'بس شامل کریں',
    'editBusTitle': 'بس میں ترمیم کریں',
    'addDriverTitle': 'ڈرائیور شامل کریں',
    'editDriverTitle': 'ڈرائیور میں ترمیم کریں',
    'addStudentTitle': 'طالب علم شامل کریں',
    'editStudentTitle': 'طالب علم میں ترمیم کریں',
    'plateNumber': 'نمبر پلیٹ',
    'capacitySeats': 'گنجائش (نشستیں)',
    'capacityMustBeNumber': 'گنجائش عدد ہونی چاہیے',
    'capacityMustBeMoreThanZero': 'گنجائش 0 سے زیادہ ہونی چاہیے',
    'active': 'فعال',
    'inactiveBusesNote':
        'غیر فعال بسیں فہرست میں رہتی ہیں مگر سروس سے باہر ہوتی ہیں۔',
    'licenceNumber': 'لائسنس نمبر',
    'assignedBus': 'تفویض شدہ بس',
    'studentIdHint': 'طالب علم نمبر (مثلاً سی ایم ایس نمبر)',
    'passSerialOptional': 'پاس نمبر (اختیاری)',
    'passSerialHint': 'ایس آر پی-483920 — طالب علم کے ڈیجیٹل بس پاس سے',
    'semesterFeePaid': 'سمسٹر فیس ادا شدہ',
    'markPaidNote':
        'صرف اس وقت ادا شدہ نشان زد کریں جب آفس نے ادائیگی کی تصدیق کر لی ہو۔',
    'fixFields': 'براہ کرم نشان زد خانے درست کریں۔',
    'pickRoute': 'براہ کرم روٹ منتخب کریں۔',
    // Admin reports.
    'shareReportCsv': 'رپورٹ CSV کے طور پر شیئر کریں',
    'shareFailed': 'اس آلے پر رپورٹ شیئر نہیں ہو سکی۔',
    'boardings': 'سوار ہونے کی تعداد',
    'studentsBoarded': 'سوار طلبہ',
    'onTimePercent': 'وقت پر',
    'avgDelay': 'اوسط تاخیر',
    'reportsStayOnDevice': 'رپورٹس اسی آلے پر رہتی ہیں',
    'reportsStaySubtitle':
        'یہ رپورٹ اس فون پر محفوظ سوار ہونے کے ریکارڈ اور سفروں سے بنی ہے — کئی فونز پر رپورٹ شیئر کرنے کے لیے بیک اینڈ درکار ہے جو جلد آ رہا ہے۔',
    'attendanceByRoute': 'روٹ کے لحاظ سے حاضری',
    'noBoardingRecords':
        'ابھی سوار ہونے کا کوئی ریکارڈ نہیں ہے — ڈرائیور موڈ میں حاضری نشان زد کریں تو یہ یہاں نظر آئے گی۔',
    'delaysByRoute': 'روٹ کے لحاظ سے تاخیر',
    'noTripsRecordedReports':
        'ابھی کوئی سفر ریکارڈ نہیں ہوا — براہ راست ٹریکنگ سے سفر مکمل کریں تو یہ یہاں نظر آئے گا۔',
    'zeroStudentsEnrolled': '0 طلبہ داخل',
    'noStudentsEnrolledRoute': 'اس روٹ پر ابھی کوئی طالب علم داخل نہیں ہے',
    'attendancePercentLine': '{unique} / {enrolled} طلبہ ({percent}٪)',
    'boardingsLine': 'سوار ہونے کی تعداد: {n}',
    'qrManualLine': 'کیو آر اسکین: {scans} · دستی: {manual}',
    'tripsOnTimeLine': 'سفر: {trips} • وقت پر: {onTime}',
    'avgWorstDelayLine': 'اوسط تاخیر: {avg} • سب سے زیادہ تاخیر: {worst}',
    'avgDelayValue': '{value} منٹ',
    'worstDelayValue': '{value} منٹ',
    'onTimePercentValue': '{value}٪',
    // Announcements.
    'markAllRead': 'سب پڑھا ہوا نشان زد کریں',
    'noAnnouncementsFeed':
        'ابھی کوئی اعلان نہیں ہے — ٹرانسپورٹ آفس یہاں تاخیر کے الرٹ اور نوٹس پوسٹ کرتا ہے۔',
    'deleteAnnouncementTitle': 'یہ اعلان حذف کریں؟',
    'announcementKindGeneral': 'عام نوٹس',
    'announcementKindDelay': 'تاخیر کا الرٹ',
    'announcementKindRouteChange': 'روٹ کی تبدیلی',
    'announcementKindUrgent': 'فوری الرٹ',
    'postAnnouncementTitle': 'اعلان پوسٹ کریں',
    'titleField': 'عنوان',
    'titleHint': 'مثلاً روٹ اے 15 منٹ دیر سے ہے',
    'titleRequired':
        'عنوان شامل کریں تاکہ طلبہ کو معلوم ہو کہ یہ کس بارے میں ہے۔',
    'messageField': 'پیغام',
    'messageHint': 'طلبہ کو کیا معلوم ہونا چاہیے؟',
    'messageRequired': 'پیغام خود شامل کریں۔',
    'typeField': 'قسم',
    'allRoutes': 'تمام روٹس',
    // Driver mode.
    'boardedOfTotal': '{total} میں سے {boarded} سوار ہوئے',
    'noRoutesAvailable': 'کوئی روٹ دستیاب نہیں ہے۔',
    'scanPassQr': 'پاس کیو آر اسکین کریں',
    'noStudentsForRoute':
        '{route} کے لیے ابھی کوئی طالب علم ریکارڈ نہیں ہے۔ پہلے ٹرانسپورٹ آفس ڈیش بورڈ میں طلبہ شامل کریں — اس فہرست میں صرف وہ طلبہ دکھائے جاتے ہیں جو آفس نے ریکارڈ کیے ہیں۔',
    'attendanceOnDeviceOnly': 'حاضری صرف اسی آلے پر ریکارڈ ہوتی ہے۔',
    'boardedAt': '{time} پر سوار ہوئے',
    'board': 'سوار کریں',
    'removeBoardingTitle': 'سوار ہونے کا ریکارڈ ہٹائیں؟',
    'removeBoardingBody':
        '{name} کو {time} پر سوار نشان زد کیا گیا تھا۔ ریکارڈ ہٹا دیں؟',
    // Driver scan.
    'scanBoardingTitle': 'سوار ہونے کی اسکیننگ — {route}',
    'cameraUnavailableStudent':
        'کیمرہ دستیاب نہیں ہے — نیچے طالب علم نمبر یا پاس نمبر درج کریں۔',
    'pointCameraStudent':
        'کیمرہ طالب علم کے پاس کیو آر کوڈ کی طرف کریں، یا ان کا طالب علم نمبر یا پاس نمبر لکھیں:',
    'studentIdOrPassSerial': 'طالب علم نمبر یا پاس نمبر',
    'studentIdOrPassHint': 'F24-BSSE-0068 or SRP-483920',
    'scanAnother': 'ایک اور اسکین کریں',
    'boardedAtResult': '{name} {time} پر سوار ہوئے۔',
    'alreadyBoarded': '{name} آج پہلے ہی سوار ہو چکے ہیں۔',
    'alreadyBoardedAt': '{name} آج {time} پر پہلے ہی سوار ہو چکے ہیں۔',
    'wrongRoute':
        '{name} {route} پر ہے، {currentRoute} پر نہیں — روٹ چیک کریں اور دوبارہ اسکین کریں۔',
    'notRecognised':
        'پہچانا نہیں گیا — طالب علم کو فہرست سے دستی طور پر نشان زد کریں۔',
    'anotherRoute': 'کسی اور روٹ',
    // University branding.
    'universityBranding': 'یونیورسٹی کی برانڈنگ',
    'brandingIntro':
        'اپنی یونیورسٹی کا نام، ٹیگ لائن اور برانڈ رنگ منتخب کریں۔ نام ہوم اسکرین، ایڈمن ڈیش بورڈ، ڈیجیٹل بس پاس اور رپورٹ CSV میں دکھایا جاتا ہے۔',
    'universityName': 'یونیورسٹی کا نام',
    'taglineHint': 'ٹیگ لائن (مثلاً کیمپس کا نام)',
    'brandColour': 'برانڈ رنگ',
    'resetBrandingTitle': 'یونیورسٹی کی برانڈنگ ری سیٹ کریں؟',
    'resetBrandingBody':
        'اس سے پہلے سے طے شدہ پروفائل بحال ہو جائے گا — رفاہ انٹرنیشنل یونیورسٹی، ساہیوال کیمپس — اور اس فون پر محفوظ برانڈنگ ختم ہو جائے گی۔',
    'brandingSaved': 'یونیورسٹی کی برانڈنگ محفوظ ہو گئی',
    'brandingReset': 'یونیورسٹی کی برانڈنگ پہلے جیسی کر دی گئی',
    'enterUniversityName': 'یونیورسٹی کا نام درج کریں',
    'universityNameTooLong': 'یونیورسٹی کا نام 80 حروف یا اس سے کم ہونا چاہیے',
    'brandColorTeal': 'ٹیل',
    'brandColorNavy': 'نیوی',
    'brandColorGreen': 'سبز',
    'brandColorMaroon': 'میرون',
    'brandColorPlum': 'جامنی',
    // Bus pass.
    'setupPassIntro':
        'اپنا سمسٹر بس پاس بنائیں۔ یہ صرف اس فون پر رہتا ہے — کسی اکاؤنٹ کی ضرورت نہیں۔',
    'busRouteField': 'بس روٹ',
    'semesterField': 'سمسٹر (مثلاً خزاں 2026)',
    'semesterFeeField': 'سمسٹر فیس (روپے)',
    'feeStartsSample':
        'فیس نمونے کے طور پر 12,000 روپے سے شروع ہوتی ہے — اسے اپنی یونیورسٹی کی فیس کے مطابق بدل لیں۔ کوئی اصل یونیورسٹی فیس شامل نہیں ہے۔',
    'fillNameIdSemester': 'اپنا نام، طالب علم نمبر اور سمسٹر درج کریں۔',
    'enterSemesterFee': 'سمسٹر فیس روپوں میں درج کریں۔',
    'pickYourRoute': 'اپنا بس روٹ منتخب کریں۔',
    'createMyBusPass': 'میرا بس پاس بنائیں',
    'showCodeConductor': 'یہ کوڈ کنڈکٹر کو دکھائیں۔ یہ آف لائن کام کرتا ہے۔',
    'removeBusPassTitle': 'بس پاس ہٹائیں؟',
    'removeBusPassBody':
        'اس سے پاس اور اس کی فیس کا ریکارڈ اس فون سے حذف ہو جائے گا۔',
    'removePass': 'پاس ہٹائیں',
    'passRowStudent': 'طالب علم',
    'passRowStudentId': 'طالب علم نمبر',
    'passRowRoute': 'روٹ',
    'passRowSemester': 'سمسٹر',
    'passRowSemesterFee': 'سمسٹر فیس',
    'passRowFee': 'فیس',
    'passRowValid': 'صحیح',
    'passRowDaysLeft': 'باقی دن',
    'feeAmount': '{amount} روپے',
    'feePaidVia': '{date} کو {method} سے ادا شدہ',
    'feeUnpaid': 'ادا نہیں ہوا',
    'renewPayFee': 'تجدید کریں — سمسٹر فیس ادا کریں',
    'paySemesterFee': 'سمسٹر فیس ادا کریں',
    'passStatusActive': 'فعال',
    'passStatusExpired': 'میعاد ختم',
    'passStatusPaid': 'ادا شدہ',
    'passStatusFeeUnpaid': 'فیس ادا نہیں ہوئی',
    'notValidYet': 'ابھی صحیح نہیں ہے',
    'seasonFall': 'خزاں',
    'seasonSummer': 'گرمیاں',
    'seasonSpring': 'بہار',
    'paymentMethodCash': 'ٹرانسپورٹ آفس میں نقد',
    'paymentMethodBank': 'بینک ٹرانسفر',
    'paymentMethodJazzCash': 'JazzCash',
    'paymentMethodEasyPaisa': 'EasyPaisa',
    // Fee payment.
    'amountPaid': 'ادا شدہ رقم (روپے)',
    'paidViaField': 'ادائیگی کا ذریعہ',
    'recordFeeAsPaid': 'فیس ادا شدہ ریکارڈ کریں',
    'enterFeeAmount': 'فیس کی رقم روپوں میں درج کریں۔',
    'paymentRecordsNote':
        'اس سے ادائیگی اس فون پر ریکارڈ ہوتی ہے تاکہ آپ کا پاس فعال نظر آئے۔ اس سے رقم منتقل نہیں ہوتی — پہلے یونیورسٹی کو ادائیگی کریں، پھر یہاں ریکارڈ کریں۔',
    'feeRecordedUntil': 'فیس ریکارڈ ہو گئی — آپ کا پاس {date} تک فعال ہے۔',
    'passIssuedByOffice':
        'آپ کا بس پاس فیس کی تصدیق کے بعد ٹرانسپورٹ آفس جاری کرتا ہے۔ طالب علم خود اپنا پاس نہیں بنا سکتا۔',
    'passSamplePreview':
        'نمونہ جھلک — آپ کا پاس ایسا نظر آئے گا۔ یہ سواری کے لیے درست نہیں ہے۔',
    'passSampleWatermark': 'نمونہ',
    'passStatusSample': 'نمونہ — درست نہیں',
    'passStatusNotIssued':
        'آفس سے جاری نہیں — ٹرانسپورٹ آفس سے دوبارہ جاری کروائیں',
    'passLegacyNote':
        'یہ پاس آفس سے اجراء سے پہلے اسی فون پر بنایا گیا تھا۔ یہ سواری کے لیے درست نہیں ہے — ٹرانسپورٹ آفس سے اصل پاس جاری کروائیں۔',
    'issuePassTitle': 'بس پاس جاری کریں',
    'issuePassIntro':
        'صرف ٹرانسپورٹ آفس کے لیے۔ طالب علم کی فیس تصدیق کرنے کے بعد پاس جاری کریں۔',
    'issuePassButton': 'پاس جاری کریں',
    'feePaidToggle': 'فیس ادا اور تصدیق شدہ',
    'receiptNoField': 'رسید نمبر (اختیاری)',
    'revokePass': 'پاس منسوخ کریں',
    'revokePassTitle': 'یہ پاس منسوخ کریں؟',
    'revokePassBody':
        'پاس اس فون سے حذف اور منسوخ نشان زد ہو جائے گا۔ طالب علم کو آفس سے نیا پاس لینا ہوگا۔',
    'passIssuedSnack': 'پاس جاری ہو گیا: {id}',
    'passSyncSynced':
        'Firestore سے ہم آہنگ ہو گیا — کنڈکٹر اس کی تصدیق کر سکتا ہے۔',
    'passSyncLocal':
        'صرف اس فون پر محفوظ ہے۔ جاری شدہ پاس ہم آہنگ کرنے کے لیے Google سے سائن ان کریں۔',
    'passSyncFailed':
        'اس فون پر محفوظ ہے۔ Firestore ہم آہنگی ناکام — کنکشن اور رولز چیک کریں۔',
    'passRowIssuedBy': 'جاری کردہ',
    'passRowReceipt': 'رسید',
    'passRowSync': 'ہم آہنگی',
    'transportOfficeIssuer': 'ٹرانسپورٹ آفس',
    'scanPassValid': 'درست پاس — {name}، {route}، {date} تک درست',
    'scanPassSample': 'درست نہیں — نمونہ پاس، سواری کے لیے درست نہیں',
    'scanPassTampered': 'درست نہیں — QR ڈیٹا بدلا یا جعلی ہے (چیک سم ناکام)',
    'scanPassExpired': 'درست نہیں — پاس کی میعاد {date} کو ختم ہو گئی',
    'scanPassNotIssued': 'درست نہیں — ٹرانسپورٹ آفس سے جاری نہیں ہوا',
    'demoLabel': 'ڈیمو',
    'haveVerificationCode': 'میرے پاس تصدیقی کوڈ ہے',
    'haveVerificationCodeBody': 'ٹرانسپورٹ آفس کا بھیجا ہوا کوڈ درج کریں۔',
    'verifyDemoOk':
        'ڈیمو کوڈ قبول ہو گیا۔ اصل استعمال میں پہلے Google سے سائن ان کریں، پھر یہ کوڈ آپ کا کردار کھولے گا۔',
    'demoUseTicketCode': 'ڈیمو: نمونہ ٹکٹ کوڈ بھریں',
    'demoResetTicket': 'ڈیمو: نمونہ ٹکٹ ری سیٹ کریں (دوبارہ آزمائیں)',
    'demoTicketResetDone':
        'نمونہ ٹکٹ ری سیٹ ہو گیا۔ تصدیق کے لیے دوبارہ اسکین کریں۔',
    'verifiedBanner': 'تصدیق ہو گئی — سواری کی اجازت دیں',
    'verifiedSampleBanner': 'تصدیق ہو گئی (ڈیمو نمونہ) — سواری کی اجازت دیں',
    'setupAdminName': 'پہلے ایڈمن کا پورا نام',
    'setupAdminEmail': 'پہلے ایڈمن کا ای میل (Google اکاؤنٹ)',
    'setupAdminNote':
        'یہ شخص ورک اسپیس کا مالک/ایڈمن بنے گا اور باقی سب کو تصدیقی دعوت بھیجے گا۔',
    'demoParentCodeHint':
        'صرف ڈیمو: یہ کوڈ نیچے والے خانے میں ڈال کر والدین لنک آزمائیں۔',
    'setupStepUniversity': 'قدم 1 از 2 — یونیورسٹی',
    'setupStepAdmin': 'قدم 2 از 2 — پہلا ایڈمن اور برانڈنگ',
    'setupNext': 'اگلا',
    'setupBack': 'واپس',
    'roleTitle': 'آپ کون ہیں؟',
    'roleBody':
        'اپنا کردار منتخب کریں۔ اصل رسائی کے لیے پھر ٹرانسپورٹ آفس کا تصدیقی کوڈ چاہیے۔',
    'roleAdminSetup': 'ایڈمن / یونیورسٹی سیٹ اپ',
    'roleAdminSetupBody':
        'پہلا ایڈمن یونیورسٹی کی جگہ بناتا ہے، پھر سب کو کوڈ سے بلاتا ہے۔',
    'verifyBackToRoles': 'کرداروں پر واپس',
    'demoGuideTitle': 'ڈیمو گائیڈ — پورا سسٹم آزمائیں',
    'demoGuideBody':
        'ہر قدم دبائیں۔ ڈیمو میں صرف نمونہ ڈیٹا ہے؛ اصل رسائی کے لیے Google سائن ان اور تصدیقی کوڈ چاہیے۔',
    'demoGuideInvite': '1۔ ایڈمن: تصدیقی کوڈ بنائیں',
    'demoGuidePass': '2۔ آفس: بس پاس جاری کریں',
    'demoGuideTicket': '3۔ آفس: منفرد ٹرپ ٹکٹ دیں',
    'demoGuideStudent': '4۔ طالب علم: میرا ٹکٹ + والدین کوڈ',
    'demoGuideTeacher': '5۔ استاد: ٹکٹ اسکین اور تصدیق',
    'demoGuideParent': '6۔ والدین: والدین کوڈ درج کریں',
    'demoGuideSetup': '7۔ ایڈمن: یونیورسٹی سیٹ اپ کریں',
    'demoGuideRoute': '8۔ طالب علم: میرا روٹ، بس اور اگلے اسٹاپ',
    'demoBanner':
        'ڈیمو — صرف نمونہ ڈیٹا۔ اصل رسائی کے لیے Google سائن ان اور ٹرانسپورٹ آفس کا تصدیقی کوڈ چاہیے۔',
    'demoRoleTitle': 'بطور جھلک دیکھیں (ڈیمو)',
    'demoRoleBody':
        'یہ نمونہ ڈیٹا کے ساتھ ڈیمو جھلک ہے۔ یہاں کردار منتخب کرنے سے اصل ریکارڈ نہیں کھلتا۔',
    'verifiedRoleNote':
        'تصدیق شدہ کردار۔ کردار بدلنے کے لیے ٹرانسپورٹ آفس سے نیا تصدیقی کوڈ چاہیے۔',
    'enterAnotherCode': 'دوسرا کوڈ درج کریں',
    'scanNotVerificationCode':
        'یہ تصدیقی کوڈ ہے، ٹکٹ نہیں۔ ٹکٹ نمبر (TKT-...) درج کریں یا ٹکٹ کا QR اسکین کریں۔',
    'verifyTitle': 'تصدیقی کوڈ درج کریں',
    'verifyBody':
        'ٹرانسپورٹ آفس کا کوڈ درج کریں جو آپ کے طالب علم نمبر یا ای میل کے لیے جاری ہوا۔ اس کے بغیر اصل حصہ بند رہے گا۔',
    'verifyCodeField': 'تصدیقی کوڈ',
    'verifyIdField': 'طالب علم نمبر یا ای میل جس کے لیے جاری ہوا',
    'verifyButton': 'تصدیق کریں اور کھولیں',
    'verifyFillBoth': 'کوڈ اور اپنا طالب علم نمبر یا ای میل دونوں درج کریں۔',
    'verifyErrorBadFormat':
        'یہ تصدیقی کوڈ جیسا نہیں لگتا۔ ایڈمن کوڈ HUM-XXXX-XXXX جیسا ہوتا ہے۔ سیٹ اپ والا یونیورسٹی کوڈ پہلے ایڈمن کے لیے بھی کام کرتا ہے۔',
    'verifyErrorNotFound':
        'کوڈ نہیں ملا۔ یہ وہی کوڈ ہونا چاہیے جو ایڈمن نے آپ کے لیے بنایا ہو۔ ہر حرف چیک کر کے دوبارہ کوشش کریں۔',
    'verifyErrorExpired':
        'اس کوڈ کی میعاد ختم ہو گئی ہے۔ ٹرانسپورٹ آفس سے نیا کوڈ لیں۔',
    'verifyErrorUsed':
        'یہ کوڈ پہلے استعمال ہو چکا ہے۔ کوڈ صرف ایک بار کام کرتا ہے۔',
    'verifyErrorRevoked': 'یہ کوڈ ٹرانسپورٹ آفس نے منسوخ کر دیا ہے۔',
    'verifyErrorMismatch':
        'یہ کوڈ کسی اور طالب علم نمبر یا ای میل کے لیے جاری ہوا تھا۔',
    'verifyErrorOffline':
        'کوڈ چیک نہیں ہو سکا۔ کنکشن چیک کر کے دوبارہ کوشش کریں۔',
    'verifyBootstrapNote':
        'پہلا ٹرانسپورٹ آفس ایڈمن یونیورسٹی IT بناتی ہے۔ کوئی خفیہ کوڈ نہیں ہے۔',
    'verifyDemoInstead': 'اس کے بجائے ڈیمو دیکھیں (نمونہ ڈیٹا)',
    'invitesTitle': 'تصدیقی دعوتیں',
    'invitesIntro':
        'طالب علم، والدین، ڈرائیور یا آفس رکن کو ایک بار استعمال ہونے والا کوڈ بھیجیں۔ یہ 7 دن میں ختم ہوتا ہے اور صرف وہی کردار کھولتا ہے۔',
    'invitesDemoNote':
        'ایڈمن (ڈیمو): کوڈ اسی ڈیوائس پر محفوظ ہوتے ہیں۔ Google سائن ان کے بعد یہیں کوڈ درج کریں؛ ڈیمو کوڈ صرف ڈیمو جھلک کھولتا ہے، اصل ڈیٹا نہیں۔',
    'inviteRoleField': 'کردار',
    'inviteIdentifierField': 'طالب علم نمبر یا ای میل',
    'inviteCreateButton': 'دعوتی کوڈ بنائیں',
    'inviteFillIdentifier':
        'وہ طالب علم نمبر یا ای میل درج کریں جس کے لیے یہ دعوت ہے۔',
    'inviteCreated': 'دعوت بن گئی: {code}',
    'invitesListTitle': 'دعوتیں',
    'invitesEmpty': 'ابھی کوئی دعوت نہیں۔',
    'adminVerificationCodes': 'تصدیقی کوڈ',
    'adminVerificationCodesBody':
        'صرف ایڈمن: ہر کردار کھولنے والے کوڈ بنائیں، بھیجیں، منسوخ کریں اور دوبارہ بنائیں۔ طالب علم، والدین، استاد اور ڈرائیور صرف کوڈ درج کرتے ہیں۔',
    'inviteExpiryField': 'کوڈ کی میعاد',
    'inviteExpiryDays': '{days} دن',
    'inviteFilterAll': 'تمام',
    'inviteFilterActive': 'فعال',
    'inviteFilterUsed': 'استعمال شدہ',
    'inviteFilterExpired': 'میعاد ختم',
    'inviteCopyCode': 'کوڈ نقل کریں',
    'inviteCodeCopied': 'کوڈ نقل ہو گیا۔',
    'inviteRegenerate': 'دوبارہ بنائیں',
    'inviteRedeemedBy': '{who} نے استعمال کیا · {date}',
    'inviteCreatedOn': 'بنایا گیا {date}',
    'inviteStatusActive': 'فعال',
    'inviteStatusExpired': 'میعاد ختم',
    'inviteStatusRevoked': 'منسوخ',
    'inviteStatusRedeemed': 'استعمال شدہ',
    'inviteExpires': 'میعاد {date} تک',
    'inviteShare': 'دعوت شیئر کریں',
    'inviteRevoke': 'دعوت منسوخ کریں',
    'inviteCopied': 'دعوتی پیغام نقل ہو گیا۔',
    'roleTeacher': 'استاد',
    'roleTeacherBody': 'سواری کے وقت طالب علم کے ٹکٹ کی تصدیق کریں',
    'myTicket': 'میرا ٹکٹ',
    'tripTickets': 'سفر کے ٹکٹ',
    'ticketRotatesNote':
        'QR ہر 30 سیکنڈ میں نیا ہوتا ہے۔ اسکرین شاٹ ختم ہو جاتا ہے۔',
    'ticketNewCodeIn': 'نیا کوڈ {seconds} سیکنڈ میں',
    'ticketPaymentPaid': 'ادا شدہ — {amount} روپے',
    'ticketPaymentUnpaid': 'ادائیگی باقی — {amount} روپے',
    'ticketUsed': 'استعمال شدہ / ختم',
    'ticketActive': 'فعال',
    'ticketSeat': 'نشست {seat}',
    'ticketNoneYet':
        'ابھی کوئی ٹکٹ نہیں ملا۔ ٹرانسپورٹ آفس آپ کا سفر ٹکٹ دیتا ہے، یا اپنے روٹ پر نشست بک کریں۔',
    'ticketAllotTitle': 'سفر ٹکٹ دیں',
    'ticketAllotButton': 'ٹکٹ دیں',
    'ticketAllotted': 'ٹکٹ مل گیا: {id}',
    'ticketVerifyBoarding': 'تصدیق کریں / سواری کی اجازت دیں',
    'ticketDeny': 'سواری روکیں',
    'ticketVerified': 'سواری کی تصدیق ہو گئی۔ ٹکٹ اب استعمال شدہ ہے۔',
    'ticketDenied': 'سواری روک دی گئی۔',
    'scanTicketExpiredScreenshot':
        'ختم شدہ اسکرین شاٹ — QR کوڈ 30 سیکنڈ سے پرانا ہے۔ طالب علم سے اصل ٹکٹ کھلوائیں۔',
    'scanTicketAlreadyUsed':
        'ختم / پہلے استعمال شدہ — {by} نے {time} پر تصدیق کی',
    'scanTicketDuplicateAlert': 'ٹکٹ دوبارہ اسکین ہوا: {name} ({id}) {time} پر',
    'scanTicketUnpaidWarning':
        'ادائیگی باقی کی وارننگ: {amount} روپے ادا نہیں ہوئے۔',
    'scanTicketSample': 'نمونہ ٹکٹ — صرف ڈیمو، سواری کے لیے درست نہیں',
    'scanTicketValid': 'سواری کی تصدیق ہو گئی۔ ٹکٹ اب استعمال شدہ ہے۔',
    'duplicateAlertsTitle': 'دوبارہ اسکین الرٹس',
    'myRouteOnly': 'آپ کا روٹ',
    'etaUnavailable': 'آمد کا وقت دستیاب نہیں — بس لائیو جگہ شیئر نہیں کر رہی',
    'etaMinutes': 'آمد تقریباً {minutes} منٹ',
    'nextStop': 'اگلا اسٹاپ',
    'noAllottedRoute':
        'ابھی کوئی روٹ نہیں ملا۔ ٹرانسپورٹ آفس کے سفر دینے کے بعد آپ کا روٹ یہاں نظر آئے گا۔',
    'setupTitle': 'اپنی یونیورسٹی ورک اسپیس بنائیں',
    'setupBody':
        'یونیورسٹی کے لیے پہلی سیٹ اپ۔ پروڈکشن موڈ خالی شروع ہوتا ہے، صرف اصل ڈیٹا، کوئی ڈیمو ڈیٹا نہیں۔ آپ ورک اسپیس کے مالک/ایڈمن بنیں گے، پھر روٹس بنائیں اور دعوت دیں۔',
    'setupUniversityName': 'یونیورسٹی کا نام',
    'setupCity': 'شہر',
    'setupCampus': 'کیمپس',
    'setupBrandColour': 'برانڈ رنگ',
    'setupCreateButton': 'ورک اسپیس بنائیں (پروڈکشن)',
    'setupFillAll': 'یونیورسٹی کا نام، شہر اور کیمپس درج کریں۔',
    'setupCreated':
        'ورک اسپیس بن گئی: {name}۔ یونیورسٹی کوڈ: {code}۔ ڈیمو ڈیٹا اب چھپ گیا ہے۔',
    'setupEntry': 'یونیورسٹی سیٹ اپ کریں (پروڈکشن)',
    'parentLinkCode': 'والدین لنک کوڈ: {code}',
    'parentLinkNote':
        'یہ کوڈ اپنے والدین کو دیں۔ یہ ایک والدین اکاؤنٹ کو صرف اسی طالب علم سے جوڑتا ہے۔',
    'parentLinkEnter': 'اپنے بچے کے ٹکٹ/پاس سے والدین لنک کوڈ درج کریں',
    'parentLinkButton': 'اپنے بچے سے جوڑیں',
    'parentLinkOk': 'جوڑ دیا گیا۔ اب آپ صرف اپنے بچے کا روٹ اور ٹکٹ دیکھیں گے۔',
    'parentLinkError':
        'کوڈ قبول نہیں ہوا: غلط، منسوخ، یا پہلے کسی اور والدین سے جڑا ہوا۔',
    'parentLinkRegenerate': 'والدین کوڈ نیا بنائیں',
    // Live map.
    'locationUnavailableTitle':
        'مقام دستیاب نہیں ہے — اپنی بس نقشے پر دیکھنے کے لیے لوکیشن آن کریں',
    'locationPermissionOff': 'اس ایپ کے لیے لوکیشن کی اجازت بند ہے۔',
    'locationServicesOff': 'لوکیشن سروسز بند ہیں۔',
    'noGpsFixYet': 'ابھی تک جی پی ایس سگنل نہیں ملا۔',
    'mapScopeNote':
        'یہ نقشہ اس فون کی جی پی ایس جگہ دکھاتا ہے۔ بسیں تب نظر آتی ہیں جب ڈرائیور روٹ کی لائیو جگہ شیئر کرے۔',
    'youOnTheBus': 'آپ — بس میں',
    'zoomIn': 'قریب کریں',
    'zoomOut': 'دور کریں',
    'centreOnMe': 'مجھ پر مرکوز کریں',
    'followMe': 'میرے ساتھ چلیں',
    'waitingFirstFix': 'پہلے جی پی ایس سگنل کا انتظار ہے…',
    'gpsFixesTrailSingular': 'اس سفر کی راہ پر 1 جی پی ایس سگنل۔',
    'gpsFixesTrailPlural': 'اس سفر کی راہ پر {n} جی پی ایس سگنل۔',
    // QR ticket.
    'ticketRowJourney': 'سفر',
    'ticketRowDate': 'تاریخ',
    'ticketRowSeat': 'نشست',
    // QR scan.
    'scanTicket': 'ٹکٹ اسکین کریں',
    'cameraUnavailableTicket': 'کیمرہ دستیاب نہیں ہے — نیچے ٹکٹ کوڈ درج کریں۔',
    'pointCameraTicket':
        'کیمرہ طالب علم کے کیو آر کوڈ کی طرف کریں، یا کوڈ لکھیں:',
    'ticketCode': 'ٹکٹ کوڈ',
    'ticketCodeHint': 'TKT-000001-XXXXXX',
    'validTicket':
        'درست ٹکٹ — {route}، نشست {seat}۔ استعمال شدہ نشان زد کر دیا گیا۔',
    'alreadyUsed': 'پہلے ہی استعمال ہو چکا ہے — یہ ٹکٹ پہلے اسکین ہو چکا ہے۔',
    'unknownCode':
        'نامعلوم کوڈ — اس کوڈ والا کوئی ٹکٹ اس فون پر جاری نہیں ہوا۔',
    'badFormat':
        'یہ سیف رائیڈ ٹکٹ کوڈ نہیں ہے — کوڈ چیک کریں اور دوبارہ کوشش کریں۔',
    // Trip tracking.
    'scheduledDeparture': 'طے شدہ روانگی {label}',
    'gpsLive': 'جی پی ایس جاری ہے — آپ کا سفر ٹریک ہو رہا ہے۔',
    'gpsDeniedManual':
        'لوکیشن کی اجازت نہیں ملی — دستی موڈ: سفر پھر بھی ریکارڈ ہوگا، بغیر لوکیشن راہ کے۔',
    'gpsOffManual':
        'اس ایپ کے لیے لوکیشن کی اجازت بند ہے — دستی موڈ: سفر پھر بھی ریکارڈ ہوگا، بغیر لوکیشن راہ کے۔',
    'gpsServicesOffManual':
        'لوکیشن سروسز بند ہیں — دستی موڈ: سفر پھر بھی ریکارڈ ہوگا، بغیر لوکیشن راہ کے۔',
    'gpsUnavailableManual':
        'اس آلے پر جی پی ایس دستیاب نہیں ہے — دستی موڈ: سفر پھر بھی ریکارڈ ہوگا، بغیر لوکیشن راہ کے۔',
    'startingGps': 'جی پی ایس شروع ہو رہا ہے…',
    'distanceTravelled': 'طے شدہ فاصلہ',
    'gpsFixes': 'جی پی ایس سگنل',
    'elapsed': 'گزرا ہوا وقت',
    'iveArrived': 'میں پہنچ گیا ہوں',
    'recording': 'ریکارڈ ہو رہا ہے…',
    'arrivalNote':
        'آمد ریکارڈ کرتی ہے کہ بس طے شدہ روانگی کے مقابلے میں کتنی دیر سے نکلی، تاکہ اگلی تاخیر کی پیش گوئی اس سفر سے سیکھے۔',
    'arrivedSafely': 'بحفاظت پہنچ گئے',
    'arrivedAt': '{label} پر پہنچ گئے۔',
    'delayRecorded':
        'تاخیر ریکارڈ ہو گئی: {schedule} کے شیڈول کے مقابلے میں {minutes} منٹ دیر۔',
    'distanceTravelledSummary':
        'طے شدہ فاصلہ: {fixes} جی پی ایس سگنل پر {distance}۔',
    'parentAlertSent':
        'والدین کی اطلاع اس فون پر نوٹیفکیشن کے طور پر بھیج دی گئی۔',
    'parentAlertRecorded':
        'والدین کی اطلاع ریکارڈ ہو گئی (نوٹیفکیشن کے لیے الرٹ آن اور اینڈرائیڈ/آئی او ایس درکار ہے — ویب پر یہ ایپ میں ریکارڈ ہوتی ہے)۔',
    'tagline': 'Smart University Transport',
    'taglineUrdu': 'ہر راستے میں تمہارے ساتھ',
    'navHome': 'ہوم',
    'navLiveTrack': 'لائیو ٹریک',
    'navRoutes': 'روٹس',
    'navAlerts': 'الرٹس',
    'navMore': 'مزید',
    'continueWithGoogle': 'گوگل سے جاری رکھیں',
    'continueAsGuest': 'مہمان کے طور پر جاری رکھیں',
    'guestDemoNote': 'مہمان موڈ اس ڈیوائس پر یونیورسٹی کا مکمل ڈیمو کھولتا ہے',
    'signInTitle': 'یونیورسٹی ٹرانسپورٹ، ہر راستے میں تمہارے ساتھ',
    'signInBody':
        'اپنی بس لائیو دیکھیں، ڈیجیٹل پاس رکھیں، اور تاخیر و حفاظت کے الرٹس اردو اور انگریزی میں پائیں',
    'googleSetupNotice':
        'گوگل سائن ان یونیورسٹی اکاؤنٹ جڑنے پر فعال ہوگا۔ مہمان موڈ ابھی کام کرتا ہے',
    'signInFailed':
        'گوگل سائن ان مکمل نہیں ہو سکا۔ دوبارہ کوشش کریں یا مہمان کے طور پر جاری رکھیں',
    'orSignInWithEmail': 'یا ای میل سے سائن ان کریں',
    'emailField': 'ای میل',
    'emailHint': 'you@example.com',
    'passwordField': 'پاس ورڈ',
    'signInButton': 'سائن ان کریں',
    'createAccountButton': 'اکاؤنٹ بنائیں',
    'noAccountCreate': 'نئے ہیں؟ اکاؤنٹ بنائیں',
    'haveAccountSignIn': 'پہلے سے اکاؤنٹ ہے؟ سائن ان کریں',
    'forgotPassword': 'پاس ورڈ بھول گئے؟',
    'passwordResetSent':
        'پاس ورڈ بدلنے کی ای میل بھیج دی گئی ہے۔ اپنا ان باکس اور اسپام فولڈر دیکھیں۔',
    'enterEmailForReset':
        'پہلے اپنی ای میل لکھیں، پھر پاس ورڈ بھول گئے پر ٹیپ کریں۔',
    'invalidEmailMessage': 'درست ای میل ایڈریس لکھیں۔',
    'passwordTooShort': 'پاس ورڈ کم از کم 6 حروف کا ہونا چاہیے۔',
    'showPassword': 'پاس ورڈ دکھائیں',
    'hidePassword': 'پاس ورڈ چھپائیں',
    'googleRedirecting': 'گوگل سائن ان کھل رہا ہے۔ براہ کرم انتظار کریں۔',
    'authErrorCancelled':
        'سائن ان منسوخ ہو گیا۔ گوگل سے جاری رکھیں پر ٹیپ کر کے اپنا اکاؤنٹ چنیں۔',
    'authErrorPopup':
        'اس براؤزر میں گوگل سائن ان کی ونڈو نہیں کھل سکی۔ دوبارہ کوشش کریں یا نیچے ای میل سے سائن ان کریں۔',
    'authErrorUnauthorizedDomain':
        'یہ ویب سائٹ ابھی سائن ان کے لیے منظور نہیں ہے۔ براہ کرم ٹرانسپورٹ آفس کو بتائیں۔',
    'authErrorInvalidCredential':
        'ای میل یا پاس ورڈ درست نہیں ہے۔ دونوں چیک کر کے دوبارہ کوشش کریں۔',
    'authErrorUserNotFound':
        'اس ای میل کا کوئی اکاؤنٹ نہیں ملا۔ پہلے اکاؤنٹ بنائیں۔',
    'authErrorEmailInUse':
        'اس ای میل کا اکاؤنٹ پہلے سے موجود ہے۔ اس کے بجائے سائن ان کریں۔',
    'authErrorAccountExistsDifferent':
        'یہ ای میل پہلے سے کسی اور طریقے سے سائن ان ہوتی ہے۔ گوگل سے جاری رکھیں آزمائیں۔',
    'authErrorWeakPassword': 'مضبوط پاس ورڈ چنیں، کم از کم 6 حروف کا۔',
    'authErrorInvalidEmail': 'درست ای میل ایڈریس لکھیں۔',
    'authErrorNetwork':
        'سائن ان سروس سے رابطہ نہیں ہو سکا۔ انٹرنیٹ چیک کر کے دوبارہ کوشش کریں۔',
    'authErrorProviderDisabled':
        'ای میل سائن ان ابھی فائر بیس میں آن نہیں ہے۔ گوگل سے جاری رکھیں، یا ایڈمن سے ای میل/پاس ورڈ سائن ان آن کروائیں۔',
    'authErrorTooManyRequests':
        'بہت زیادہ کوششیں ہو گئی ہیں۔ چند منٹ رک کر دوبارہ کوشش کریں۔',
    'authErrorUserDisabled':
        'یہ اکاؤنٹ بند کر دیا گیا ہے۔ براہ کرم ٹرانسپورٹ آفس سے رابطہ کریں۔',
    'authErrorNotConfigured':
        'سائن ان ابھی جڑا نہیں ہے۔ مہمان موڈ ابھی کام کرتا ہے۔',
    'authErrorUnknown':
        'سائن ان مکمل نہیں ہو سکا۔ دوبارہ کوشش کریں یا مہمان کے طور پر جاری رکھیں۔',
    'signedInAs': '{name} کے طور پر سائن ان ہیں',
    'guestUser': 'مہمان',
    'signOut': 'سائن آؤٹ',
    'backLabel': 'واپس',
    'chooseRole': 'ہمراہ کون استعمال کر رہا ہے؟',
    'chooseRoleBody':
        'آپ کا کردار طے کرتا ہے کہ کون سے اوزار پہلے کھلیں۔ بعد میں مزید صفحے سے بدل سکتے ہیں',
    'roleStudent': 'طالب علم',
    'roleStudentBody': 'روٹس، لائیو ٹریکنگ، پاس اور ٹکٹ',
    'roleParent': 'والدین',
    'roleParentBody': 'بس کی لائیو جگہ اور بحفاظت پہنچنے کے الرٹس',
    'roleDriver': 'ڈرائیور',
    'roleDriverBody': 'بس کی لائیو جگہ شیئر کریں اور سواری درج کریں',
    'roleOffice': 'ٹرانسپورٹ آفس',
    'roleOfficeBody': 'بسیں، ڈرائیور، طلبہ، رپورٹس اور اعلانات',
    'changeRole': 'کردار بدلیں',
    'yourRole': 'آپ کا کردار',
    'dashboardTitle': 'آج کیمپس میں',
    'liveNow': 'ابھی لائیو',
    'nextDepartures': 'اگلی روانگیاں',
    'quickActions': 'فوری اوزار',
    'boardedToday': 'آج سوار ہوئے',
    'unreadAlerts': 'نہ پڑھے الرٹس',
    'howItWorks': 'ہمراہ کیسے کام کرتا ہے',
    'howStep1': 'اپنا روٹ اور روانگی چنیں',
    'howStep1Body': 'نکلنے سے پہلے وقت اور متوقع تاخیر دیکھیں',
    'howStep2': 'بس کو لائیو دیکھیں',
    'howStep2Body': 'نقشے پر بس دیکھیں اور ضرورت ہو تو اپنی جگہ شیئر کریں',
    'howStep3': 'پاس سے سوار ہوں',
    'howStep3Body':
        'کیو آر پاس یا ٹکٹ دکھائیں۔ کنڈکٹر آف لائن بھی اسکین کر سکتا ہے',
    'forStudents': 'طلبہ کے لیے',
    'forStudentsBody':
        'اسٹاپ پر اندازے ختم۔ لائیو جگہ، تاخیر کے الرٹس، ڈیجیٹل پاس اور ایمرجنسی ایک ہی جگہ',
    'forParents': 'والدین کے لیے',
    'forParentsBody':
        'بس کو اس کے روٹ پر دیکھیں اور بحفاظت پہنچنے کا الرٹ اردو یا انگریزی میں پائیں',
    'forUniversity': 'یونیورسٹی کے لیے',
    'forUniversityBody':
        'روٹس، بسیں، ڈرائیور، طلبہ، سواری کی حاضری، تاخیر کی رپورٹس اور اعلانات ایک ہی ڈیش بورڈ سے',
    'searchRoutes': 'روٹ تلاش کریں',
    'sampleOnly': 'نمونہ',
    'yourRoutesOnly': 'آپ کے روٹس',
    'noRoutesFound': 'آپ کی تلاش سے کوئی روٹ نہیں ملا',
    'routeDetail': 'روٹ کی تفصیل',
    'departureTime': 'روانگی',
    'expectedDelay': 'متوقع تاخیر',
    'fromLabel': 'کہاں سے',
    'toLabel': 'کہاں تک',
    'alertsCentre': 'الرٹس سینٹر',
    'noAlerts': 'ابھی کوئی الرٹ نہیں',
    'noAlertsBody': 'تاخیر کے الرٹس، اعلانات اور حفاظتی نوٹس یہاں آئیں گے',
    'delayAlertTitle': '{route} میں تاخیر ہو سکتی ہے',
    'delayAlertBody': 'حالیہ سفروں کی بنیاد پر متوقع تاخیر تقریباً {n} منٹ ہے',
    'infoSeverity': 'معلومات',
    'delaySeverity': 'تاخیر',
    'emergencySeverity': 'ایمرجنسی',
    'alertsIntro': 'اعلانات، روٹ کی تاخیر اور حفاظتی نوٹس ایک ہی جگہ',
    'speed': 'رفتار',
    'accuracy': 'جی پی ایس درستگی',
    'lastUpdated': 'آخری اپڈیٹ',
    'trailDistance': 'طے شدہ فاصلہ',
    'shareMyLocation': 'میری جگہ شیئر کریں',
    'shareLocationText': 'ہمراہ پر میری لائیو جگہ: {link}',
    'locationCopied': 'جگہ کا لنک نقل ہو گیا',
    'liveBuses': 'لائیو بسیں',
    'noLiveBuses': 'ابھی کوئی بس لائیو جگہ شیئر نہیں کر رہی',
    'busSharingNote':
        'بس شیئرنگ یونیورسٹی اکاؤنٹ سے فعال ہوگی۔ آپ کی اپنی جی پی ایس ٹریکنگ ابھی کام کرتی ہے',
    'startSharingBus': 'اس بس کی جگہ شیئر کرنا شروع کریں',
    'stopSharingBus': 'شیئرنگ روکیں',
    'sharingBusFor': '{route} کی لائیو جگہ شیئر ہو رہی ہے',
    'chooseRouteToShare': 'شیئر کرنے کے لیے روٹ چنیں',
    'driverNameLabel': 'ڈرائیور کا نام',
    'staleBus': 'آخری بار {n} منٹ پہلے دیکھی گئی',
    'liveBusFresh': 'لائیو، {n} سیکنڈ پہلے اپڈیٹ',
    'updatedJustNow': 'ابھی اپڈیٹ ہوئی',
    'metres': 'میٹر',
    'km': 'کلومیٹر',
    'kmh': 'کلومیٹر فی گھنٹہ',
    'aboutHumrah': 'ہمراہ کے بارے میں',
    'safetyPrivacy': 'حفاظت اور پرائیویسی',
    'helpFaq': 'مدد اور عام سوالات',
    'contactOffice': 'ٹرانسپورٹ آفس سے رابطہ',
    'moreTitle': 'مزید',
    'aboutBody':
        'ہمراہ پاکستانی یونیورسٹیوں کے لیے اسمارٹ ٹرانسپورٹ ہے۔ ڈرائیور جگہ شیئر کرے تو لائیو بس ٹریکنگ، شیڈول اور ریکارڈ شدہ سفروں سے تاخیر کا اندازہ، ڈیجیٹل سمسٹر پاس، آف لائن کیو آر ٹکٹ، سواری کی حاضری، ایمرجنسی الرٹس، اعلانات اور انتظامی رپورٹس اردو اور انگریزی میں ایک ساتھ',
    'aboutBenefitsTitle': 'یونیورسٹی کو کیا ملتا ہے',
    'aboutBenefit1':
        'طلبہ اسٹاپ پر اندھیرے میں نہیں کھڑے رہتے، کیونکہ بس کی جگہ اور متوقع تاخیر نظر آتی ہے',
    'aboutBenefit2':
        'والدین کو بحفاظت پہنچنے کے الرٹس ملتے ہیں اور وہ روٹ دیکھ سکتے ہیں',
    'aboutBenefit3':
        'ٹرانسپورٹ آفس روٹس، بسیں، ڈرائیور اور طلبہ سنبھالتا ہے اور حاضری و تاخیر کی رپورٹس سی ایس وی میں نکالتا ہے',
    'aboutBenefit4':
        'ہر یونیورسٹی ایپ کو اپنے نام، نعرے اور رنگ سے سجا سکتی ہے',
    'pilotTitle': 'پائلٹ پروگرام',
    'pilotBody':
        'ہمراہ یونیورسٹی ٹرانسپورٹ آفس کے ساتھ ایک سمسٹر کے پائلٹ کے لیے تیار ہے۔ پائلٹ شروع کرنے کے لیے اپنے روٹس اور بسوں کی تعداد کے ساتھ ٹرانسپورٹ آفس صفحے سے رابطہ کریں',
    'safetyBody':
        'جگہ صرف اس وقت استعمال ہوتی ہے جب آپ سفر ٹریک کریں یا بس شیئر کریں۔ ایمرجنسی اس لمحے کی جگہ ریکارڈ کرتی ہے جب جی پی ایس دستیاب ہو۔ مہمان کا ڈیٹا اسی ڈیوائس پر رہتا ہے۔ یونیورسٹی اکاؤنٹ جڑنے پر لائیو بس کی جگہ شیئر ہوتی ہے تاکہ اس روٹ کے طلبہ بس دیکھ سکیں',
    'privacyBody':
        'ہمراہ ذاتی ڈیٹا نہیں بیچتا۔ سائن ان میں گوگل صرف آپ کے اکاؤنٹ کی شناخت کے لیے استعمال ہوتا ہے۔ آپ کسی بھی وقت مزید صفحے سے سائن آؤٹ کر سکتے ہیں',
    'faqQ1': 'کیا ہمراہ انٹرنیٹ کے بغیر کام کرتا ہے؟',
    'faqA1':
        'پاس، کیو آر ٹکٹ، روٹس اور ریکارڈ شدہ سفر ڈیوائس پر آف لائن کام کرتے ہیں۔ لائیو بس شیئرنگ اور گوگل سائن ان کے لیے انٹرنیٹ چاہیے',
    'faqQ2': 'میری بس لائیو کیوں نظر نہیں آتی؟',
    'faqA2':
        'بس تب نظر آتی ہے جب ڈرائیور یا ٹرانسپورٹ آفس اس روٹ کی جگہ شیئر کرنا شروع کرے، جگہ کی اجازت ملی ہو اور انٹرنیٹ موجود ہو۔ لائیو ٹریک کا نقشہ ہمیشہ کھلتا ہے؛ آپ کی اپنی جگہ اجازت اور جی پی ایس فکس ملنے پر نظر آتی ہے',
    'faqQ3': 'تاخیر کی پیش گوئی کیسے کام کرتی ہے؟',
    'faqA3':
        'اندازہ شیڈول روانگی اور ڈیوائس پر ریکارڈ شدہ سفروں اور ڈرائیور رپورٹس کی تاخیر سے بنتا ہے۔ جن روٹس کا کوئی ریکارڈ شدہ سفر نہ ہو وہ نمونہ تاریخ استعمال کرتے ہیں اور یہ بات لکھی بھی ہوتی ہے۔ تاخیر کا بیج صرف روانگی کے قریب وقت میں نظر آتا ہے',
    'faqQ4': 'کیا والدین ہمراہ اردو میں استعمال کر سکتے ہیں؟',
    'faqA4':
        'جی ہاں۔ مزید صفحے سے انگریزی اور اردو میں بدلیں۔ اردو کے لیے پورا لے آؤٹ الٹ جاتا ہے',
    'contactBody':
        'روٹ کی تبدیلی، بس کے اوقات یا گم شدہ چیز کے لیے اپنی یونیورسٹی کے ٹرانسپورٹ آفس سے رابطہ کریں۔ رفاہ انٹرنیشنل یونیورسٹی، ساہیوال کیمپس کے طلبہ دفتر کے اوقات میں کیمپس کے ٹرانسپورٹ آفس آ سکتے ہیں',
    'contactHoursTitle': 'ٹرانسپورٹ آفس کے اوقات',
    'contactHoursBody':
        'پیر سے جمعہ، یونیورسٹی کے دفتر کے اوقات میں۔ روٹ کی تبدیلی، بس کے اوقات اور گم شدہ چیز کے لیے کیمپس کے ٹرانسپورٹ آفس آئیں',
    'contactDetailsNote':
        'فون اور ای میل آپ کی یونیورسٹی ہمراہ اپنانے پر شامل کرے گی، اس لیے تب تک یہاں کوئی نمبر نہیں دکھایا جاتا',
    'versionLabel': 'ورژن 0.14.3',
    'back': 'واپس',
    'close': 'بند کریں',
    'installApp': 'ایپ انسٹال کریں',
    'installAppTitle': 'اپنے فون پر ہمراہ انسٹال کریں',
    'installAppBody':
        'ہمراہ کو عام ایپ کی طرح انسٹال کریں، ہوم اسکرین پر اس کا اپنا آئیکن آ جائے گا۔ یہ پوری اسکرین پر کھلے گی اور آپ کے اسی اکاؤنٹ سے چلے گی۔',
    'installChromeTitle': 'اینڈرائیڈ (کروم)',
    'installChromeBody':
        'کروم کے اوپر دائیں طرف تین نقطوں والے مینو پر ٹیپ کریں، پھر "Install app" (یا "Add to Home screen") پر ٹیپ کر کے Install کی تصدیق کریں۔',
    'installIphoneTitle': 'آئی فون (سفاری)',
    'installIphoneBody':
        'سفاری کے نیچے شیئر بٹن پر ٹیپ کریں، نیچے اسکرول کر کے "Add to Home Screen" پر ٹیپ کریں، پھر Add پر ٹیپ کریں۔',
    'roleGateOfficeTitle': 'یہ حصہ ٹرانسپورٹ آفس کے لیے ہے',
    'roleGateDriverTitle': 'یہ حصہ ڈرائیوروں اور ٹرانسپورٹ آفس کے لیے ہے',
    'roleGateBody':
        'آپ کا موجودہ کردار یہ حصہ نہیں کھولتا۔ اگر یہ غلط ہے تو مزید میں کردار بدل لیں',
    'shareLiveLocation': 'لائیو جگہ شیئر کریں',
    'sharingNeedsSignIn':
        'لائیو جگہ شیئر کرنے کے لیے گوگل سائن ان چاہیے تاکہ طلبہ بس کی جگہ پر بھروسا کر سکیں۔ مہمان لائیو بسیں دیکھ سکتے ہیں، شیئر نہیں کر سکتے',
    'signInToShare': 'شیئر کرنے کے لیے گوگل سے سائن ان کریں',
    'lastSentAt': 'آخری بار {time} بھیجا گیا',
    'sharingWaitingGps': 'شیئرنگ آن ہے۔ پہلے جی پی ایس فکس کا انتظار ہے',
    'sharingLocationOff':
        'جگہ کی اجازت بند ہے، اس لیے یہ بس ابھی شیئر نہیں ہو سکتی۔ جگہ آن کر کے دوبارہ کوشش کریں',
    'shareNeedsLocation': 'میری جگہ شیئر کرنا آپ کی جگہ ملنے پر دستیاب ہوگا',
    'scheduledAt': 'شیڈول {label}',
    'sampleTicket': 'نمونہ ٹکٹ',
    'sampleTicketNote':
        'یہ یونیورسٹی ڈیمو کے لیے نمونہ ٹکٹ ہے۔ یہ ادا شدہ بکنگ نہیں ہے',
    'emergencyNumbers': 'پاکستان میں ہنگامی نمبر',
    'emergencyRescue': 'ریسکیو 1122',
    'emergencyPolice': 'پولیس 15',
    'emergencyEdhi': 'ایدھی 115',
    'tapToCall': 'کال کے لیے دبائیں',
    'stopsLabel': 'اسٹاپ',
    'driverAndBus': 'ڈرائیور اور بس',
    'driverAssignedByOffice': 'ڈرائیور ٹرانسپورٹ آفس مقرر کرتا ہے',
    'enterCodeManually': 'کوڈ خود لکھیں',
    'openAnnouncements': 'اعلانات',
    'myProfile': 'میرا پروفائل',
    'registerTitle': 'اپنا اکاؤنٹ بنائیں',
    'fullNameField': 'پورا نام',
    'nameRequired': 'اپنا پورا نام لکھیں',
    'cnicField': 'شناختی کارڈ / آئی ڈی (اختیاری)',
    'cnicHint': 'فارمیٹ: XXXXX-XXXXXXX-X (13 ہندسے)',
    'cnicInvalid': 'درست شناختی کارڈ نمبر لکھیں، مثلاً 35202-1234567-1',
    'confirmPasswordField': 'پاس ورڈ دوبارہ لکھیں',
    'passwordsDoNotMatch': 'پاس ورڈ آپس میں نہیں ملتے',
    'dontHaveAccount': 'اکاؤنٹ نہیں ہے؟',
    'registerLink': 'رجسٹر کریں',
    'alreadyHaveAccount': 'پہلے سے اکاؤنٹ ہے؟',
    'signInLink': 'سائن ان کریں',
    'orDivider': 'یا',
    'tripsTitle': 'سفر',
    'myTrip': 'میرا سفر',
    'createTrip': 'سفر بنائیں',
    'editTrip': 'سفر بدلیں',
    'saveTrip': 'سفر محفوظ کریں',
    'cancelTrip': 'سفر منسوخ کریں',
    'completeTrip': 'مکمل قرار دیں',
    'tripDestination': 'منزل',
    'tripPurpose': 'مقصد',
    'tripDate': 'سفر کی تاریخ',
    'returnTime': 'واپسی کا وقت',
    'tripRouteName': 'روٹ کا نام',
    'tripFrom': 'کہاں سے',
    'tripTo': 'کہاں تک',
    'tripStops': 'اسٹاپ (کوما سے الگ کریں)',
    'tripBus': 'بس نمبر',
    'assignPerson': 'اس سفر میں بندہ شامل کریں',
    'personName': 'بندے کا نام',
    'personIdOrEmail': 'طالب علم آئی ڈی یا ای میل',
    'assignAndCode': 'شامل کریں اور کوڈ بنائیں',
    'tripCodes': 'سفر کے کوڈ',
    'assignedPeople': 'شامل لوگ',
    'noTripsYet': 'ابھی کوئی سفر نہیں',
    'noTripsBody':
        'ٹرانسپورٹ آفس کے بنائے سفر یہاں نظر آئیں گے۔ ہر سفر کی اپنی بس، ڈرائیور، اساتذہ، طلبہ اور کوڈ ہوں گے۔',
    'tripActive': 'جاری',
    'tripCancelled': 'منسوخ',
    'tripCompleted': 'مکمل',
    'removeAssignment': 'ہٹائیں',
    'regenerateCode': 'نیا کوڈ',
    'revokeCode': 'کوڈ بند کریں',
    'codeRevoked': 'کوڈ بند کر دیا گیا',
    'parentCodeForStudent': 'اس طالب علم کے والدین کا کوڈ',
    'wrongTripTicket':
        'یہ ٹکٹ کسی اور سفر کا ہے۔ یہاں اس کی تصدیق نہیں ہو سکتی۔',
    'shareTripLocation': 'اس سفر کی لائیو جگہ شیئر کریں',
    'verifyTripTickets': 'اس سفر کے ٹکٹوں کی تصدیق کریں',
    'viewMyTicket': 'میرا ٹکٹ دیکھیں',
    'tripSaved': 'سفر محفوظ ہو گیا',
    'personAssigned': 'بندہ شامل ہو گیا۔ کوڈ بن گیا۔',
    'seatField': 'نشست',
    'paymentAmountField': 'ادائیگی (روپے)',
    'feePaidField': 'فیس ادا ہو گئی',
    'codeStatusActive': 'جاری',
    'codeStatusRedeemed': 'استعمال شدہ',
    'codeStatusRevoked': 'بند',
    'adminTripsBody':
        'سفر بنائیں، اس کے ڈرائیور، اساتذہ اور طلبہ شامل کریں، اور ہر بندے کو صرف اسی سفر کا الگ کوڈ دیں۔',
    'yourTripBody':
        'آپ اس سفر میں شامل ہیں۔ آپ کو صرف یہی سفر، اس کی بس اور اس کے لوگ نظر آتے ہیں۔',
    'fillTripFields': 'منزل، روٹ، کہاں سے، کہاں تک اور بس نمبر لکھیں۔',
    'fillPersonFields': 'بندے کا نام اور طالب علم آئی ڈی یا ای میل لکھیں۔',
  };

  Map<String, String> get _values {
    return language == AppLanguage.urdu ? _ur : _en;
  }

  String _t(String key) {
    final value = _values[key] ?? _en[key];
    assert(value != null, 'Missing localization for key "$key"');
    return value ?? key;
  }

  String _f(String key, Map<String, String> args) {
    var value = _t(key);
    args.forEach((name, arg) {
      value = value.replaceAll('{$name}', arg);
    });
    return value;
  }

  // -- Common -------------------------------------------------------------
  String get appName => _t('appName');
  String get cancel => _t('cancel');
  String get delete => _t('delete');
  String deleteTitle(String label) => _f('deleteTitle', {'label': label});
  String get cannotUndo => _t('cannotUndo');
  String get keep => _t('keep');
  String get keepIt => _t('keepIt');
  String get saveChanges => _t('saveChanges');
  String get add => _t('add');
  String get edit => _t('edit');
  String get done => _t('done');
  String get remove => _t('remove');
  String get tryAgain => _t('tryAgain');
  String get check => _t('check');
  String get post => _t('post');
  String get reset => _t('reset');
  String get resetToDefault => _t('resetToDefault');
  String get saveBranding => _t('saveBranding');
  String get languageLabel => _t('language');
  String get justNow => _t('justNow');
  String get yesterday => _t('yesterday');
  String get today => _t('today');
  String get last7Days => _t('last7Days');
  String get allTime => _t('allTime');
  String get noRoute => _t('noRoute');
  String get noBus => _t('noBus');
  String get route => _t('route');
  String get students => _t('students');
  String get buses => _t('buses');
  String get drivers => _t('drivers');
  String get routes => _t('routes');
  String get name => _t('name');
  String get phone => _t('phone');
  String get fullName => _t('fullName');
  String get am => _t('am');
  String get pm => _t('pm');

  String minutesAgo(int minutes) {
    if (minutes == 1) return _t('minutesAgoOne');
    return _f('minutesAgo', {'n': '$minutes'});
  }

  String hoursAgo(int hours) {
    if (hours == 1) return _t('hoursAgoOne');
    return _f('hoursAgo', {'n': '$hours'});
  }

  String busCount(int count) {
    if (count == 1) return _t('busSingular');
    return _f('busPlural', {'n': '$count'});
  }

  String driverCount(int count) {
    if (count == 1) return _t('driverSingular');
    return _f('driverPlural', {'n': '$count'});
  }

  String studentCount(int count) {
    if (count == 1) return _t('studentSingular');
    return _f('studentPlural', {'n': '$count'});
  }

  String requiredField(String label) => _f('requiredField', {'label': label});

  /// Short weekday name, e.g. "Mon" / "پیر".
  String weekdayShort(int weekday) {
    const en = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const ur = <String>[
      'پیر',
      'منگل',
      'بدھ',
      'جمعرات',
      'جمعہ',
      'ہفتہ',
      'اتوار',
    ];
    final names = language == AppLanguage.urdu ? ur : en;
    return names[(weekday - 1).clamp(0, 6)];
  }

  /// Short month name, e.g. "Dec" / "دسمبر".
  String monthShort(int month) {
    const en = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    const ur = <String>[
      'جنوری',
      'فروری',
      'مارچ',
      'اپریل',
      'مئی',
      'جون',
      'جولائی',
      'اگست',
      'ستمبر',
      'اکتوبر',
      'نومبر',
      'دسمبر',
    ];
    final names = language == AppLanguage.urdu ? ur : en;
    return names[(month - 1).clamp(0, 11)];
  }

  /// "3 Dec 2026" / "3 دسمبر 2026".
  String dateLabel(DateTime date) {
    return '${date.day} ${monthShort(date.month)} ${date.year}';
  }

  /// "Mon, 3 Dec 2026" / "پیر، 3 دسمبر 2026".
  String dateWithWeekday(DateTime date) {
    final separator = language == AppLanguage.urdu ? '، ' : ', ';
    return '${weekdayShort(date.weekday)}$separator${dateLabel(date)}';
  }

  /// "07:42".
  String timeLabel(DateTime date) {
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  /// "8:05 AM" in English, "صبح 8:05" in Urdu (period first, the
  /// natural Urdu order).
  String time12h(DateTime date) {
    final hour24 = date.hour;
    final period = hour24 >= 12 ? pm : am;
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final time = '$hour12:${date.minute.toString().padLeft(2, '0')}';
    return language == AppLanguage.urdu ? '$period $time' : '$time $period';
  }

  /// "Just now", "5m ago", "3h ago", "Yesterday", or "3 Dec 2026" —
  /// the relative label the announcements feed shows under each post.
  String relativeLabel(DateTime postedAt) {
    final now = DateTime.now();
    final diff = now.difference(postedAt);
    if (diff.inMinutes < 1) return justNow;
    if (diff.inHours < 1) return minutesAgo(diff.inMinutes);
    if (diff.inHours < 24) return hoursAgo(diff.inHours);
    final todayDate = DateTime(now.year, now.month, now.day);
    final postedDay = DateTime(postedAt.year, postedAt.month, postedAt.day);
    if (todayDate.difference(postedDay).inDays == 1) return yesterday;
    return dateLabel(postedAt);
  }

  /// "Fall 2026" / "خزاں 2026" — the default semester label for a date.
  String defaultSemesterLabel(DateTime date) {
    final season = date.month >= 8
        ? _t('seasonFall')
        : date.month >= 6
            ? _t('seasonSummer')
            : _t('seasonSpring');
    return '$season ${date.year}';
  }

  // -- Home screen --------------------------------------------------------
  String get parentAlertsTitle => _t('parentAlertsTitle');
  String get parentAlertsSubtitle => _t('parentAlertsSubtitle');
  String get parentAlertsOn => _t('parentAlertsOn');
  String get parentAlertsOff => _t('parentAlertsOff');
  String get sosActiveBanner => _t('sosActiveBanner');
  String get sosEmergency => _t('sosEmergency');
  String get myBusPass => _t('myBusPass');
  String get noPassYet => _t('noPassYet');
  String get transportOffice => _t('transportOffice');
  String get transportOfficeEmpty => _t('transportOfficeEmpty');
  String get driverMode => _t('driverMode');
  String get driverModeEmpty => _t('driverModeEmpty');
  String get liveMap => _t('liveMap');
  String get gpsChecking => _t('gpsChecking');
  String get gpsAvailable => _t('gpsAvailable');
  String get gpsUnavailable => _t('gpsUnavailable');
  String get announcements => _t('announcements');
  String get noAnnouncements => _t('noAnnouncements');
  String get scanTicketConductor => _t('scanTicketConductor');
  String get todaysRoutes => _t('todaysRoutes');
  String get sampleRoutesNote => _t('sampleRoutesNote');
  String get routesWithCustomNote => _t('routesWithCustomNote');
  String get noTripsRecorded => _t('noTripsRecorded');
  String get predictionFromRecorded => _t('predictionFromRecorded');
  String get showMyTicket => _t('showMyTicket');
  String get startTrip => _t('startTrip');
  String get onTime => _t('onTime');

  String passActiveDaysLeft(String semester, int days) {
    final key = days == 1 ? 'passActiveDaysLeft' : 'passActiveDaysLeftPlural';
    return _f(key, {
      'semester': semester,
      'days': '$days',
    });
  }

  String passStatusLine(String semester, String status) =>
      _f('passStatusLine', {'semester': semester, 'status': status});

  String officeCounts(int buses, int drivers, int students) {
    return _f('officeCounts', {
      'buses': busCount(buses),
      'drivers': driverCount(drivers),
      'students': studentCount(students),
    });
  }

  String studentsBoardedToday(int count) {
    if (count == 1) return _t('studentsBoardedTodaySingular');
    return _f('studentsBoardedTodayPlural', {'n': '$count'});
  }

  String unreadAnnouncements(int count, String title) =>
      _f('unreadAnnouncements', {'n': '$count', 'title': title});

  String allCaughtUp(String title) => _f('allCaughtUp', {'title': title});

  String tripsRecorded(int count) {
    if (count == 1) return _t('tripsRecordedSingular');
    return _f('tripsRecordedPlural', {'n': '$count'});
  }

  String departs(String label) => _f('departs', {'label': label});

  String onTimeAbout(int minutes) => _f('onTimeAbout', {'n': '$minutes'});

  String delayedAbout(int minutes) => _f('delayedAbout', {'n': '$minutes'});

  String liveTrip(String routeName) => _f('liveTrip', {'route': routeName});

  /// The delay badge on a route card: "On time", "On time (about 5 min
  /// late)", or "Delayed about 12 min".
  String delayPredictionLabel(int predictedDelayMinutes) {
    if (predictedDelayMinutes <= 0) return onTime;
    if (predictedDelayMinutes <= 3) {
      return onTimeAbout(predictedDelayMinutes);
    }
    return delayedAbout(predictedDelayMinutes);
  }

  // -- SOS ----------------------------------------------------------------
  String get sosRaiseTitle => _t('sosRaiseTitle');
  String get sosRaiseBody => _t('sosRaiseBody');
  String get sosWhatHappening => _t('sosWhatHappening');
  String get sosRouteOptional => _t('sosRouteOptional');
  String get sosNoRouteSelected => _t('sosNoRouteSelected');
  String get sosYourNameOptional => _t('sosYourNameOptional');
  String get sosNameHint => _t('sosNameHint');
  String get sosNoteOptional => _t('sosNoteOptional');
  String get sosNoteHint => _t('sosNoteHint');
  String get sosSend => _t('sosSend');
  String get sosRaisedSnack => _t('sosRaisedSnack');
  String get sosResolvedSnack => _t('sosResolvedSnack');
  String get sosCancelTitle => _t('sosCancelTitle');
  String get sosKeepAlert => _t('sosKeepAlert');
  String get sosYesCancel => _t('sosYesCancel');
  String get sosActive => _t('sosActive');
  String get sosCancelAlert => _t('sosCancelAlert');
  String get sosResolve => _t('sosResolve');
  String get sosAlertHistory => _t('sosAlertHistory');
  String get sosNoAlerts => _t('sosNoAlerts');
  String get sosTapOnlyReal => _t('sosTapOnlyReal');
  String get sosLocationUnavailable => _t('sosLocationUnavailable');
  String get sosDefaultStudentName => _t('sosDefaultStudentName');
  String get sosNotificationTitle => _t('sosNotificationTitle');
  String get sosReasonAccident => _t('sosReasonAccident');
  String get sosReasonBreakdown => _t('sosReasonBreakdown');
  String get sosReasonMedical => _t('sosReasonMedical');
  String get sosReasonHarassment => _t('sosReasonHarassment');
  String get sosReasonOther => _t('sosReasonOther');
  String get sosStatusActive => _t('sosStatusActive');
  String get sosStatusResolved => _t('sosStatusResolved');
  String get sosStatusCancelled => _t('sosStatusCancelled');

  String sosCancelBody(String reasonLabel, String time) => _f(
        'sosCancelBody',
        {'reason': reasonLabel, 'time': time},
      );

  String sosNoRouteTime(String time) => _f('sosNoRouteTime', {'time': time});

  /// "Lat 31.5204, Lon 74.3587 (±12 m)" when a position was captured,
  /// "Location unavailable" when GPS failed — never an invented position.
  /// The coordinate format is the same in both languages: numbers and
  /// unit symbols are language-neutral.
  String sosLocationLabel(
      double? latitude, double? longitude, double? accuracy) {
    if (latitude == null || longitude == null) {
      return sosLocationUnavailable;
    }
    final position =
        'Lat ${latitude.toStringAsFixed(4)}, Lon ${longitude.toStringAsFixed(4)}';
    if (accuracy == null) return position;
    return '$position (±${accuracy.toStringAsFixed(0)} m)';
  }

  /// "SOS alert — Medical — Ali Raza on Route A at 07:42. Location
  /// unavailable." The route part is dropped when no route was picked.
  String sosMessage({
    required String reasonLabel,
    required String studentName,
    String? routeName,
    required String time,
    required String locationLabel,
  }) {
    final where = routeName == null
        ? _f('sosMessageWhereTime', {'time': time})
        : _f('sosMessageWhereRoute', {'route': routeName, 'time': time});
    return _f('sosMessage', {
      'reason': reasonLabel,
      'name': studentName,
      'where': where,
      'location': locationLabel,
    });
  }

  // -- Parent alerts ------------------------------------------------------
  String arrivalAlert({
    required String routeName,
    required String stopName,
    required String arrivalLabel,
  }) =>
      _f('arrivalAlert', {
        'stop': stopName,
        'route': routeName,
        'time': arrivalLabel,
      });

  String delayAlert({
    required String routeName,
    required int predictedDelayMinutes,
  }) =>
      _f('delayAlert', {
        'route': routeName,
        'minutes': '$predictedDelayMinutes',
      });

  String get notificationSafeArrivalTitle => _t('notificationSafeArrivalTitle');
  String get notificationChannelDesc => _t('notificationChannelDesc');

  // -- Admin dashboard ----------------------------------------------------
  String get reports => _t('reports');
  String get postAnnouncement => _t('postAnnouncement');
  String get addBus => _t('addBus');
  String get addDriver => _t('addDriver');
  String get addStudent => _t('addStudent');
  String get announcementPosted => _t('announcementPosted');
  String get recordsStayOnDevice => _t('recordsStayOnDevice');
  String get recordsStaySubtitle => _t('recordsStaySubtitle');
  String get routesSampleNote => _t('routesSampleNote');
  String get addRoute => _t('addRoute');
  String get editRouteTitle => _t('editRouteTitle');
  String get sampleRouteLabel => _t('sampleRouteLabel');
  String get customRouteLabel => _t('customRouteLabel');
  String get routeNameField => _t('routeNameField');
  String get routeNameHint => _t('routeNameHint');
  String get routeFromField => _t('routeFromField');
  String get routeFromHint => _t('routeFromHint');
  String get routeToField => _t('routeToField');
  String get routeToHint => _t('routeToHint');
  String get departureTimeField => _t('departureTimeField');
  String get newRouteHistoryNote => _t('newRouteHistoryNote');
  String get routeAdded => _t('routeAdded');
  String get routeUpdated => _t('routeUpdated');
  String get routeDeleted => _t('routeDeleted');

  String editTooltip(String label) => _f('editTooltip', {'label': label});

  String routeNameTooLong(int maxLength) =>
      _f('routeNameTooLong', {'n': '$maxLength'});

  String routePlaceTooLong(String label, int maxLength) =>
      _f('routePlaceTooLong', {'label': label, 'n': '$maxLength'});
  String get noBusesYet => _t('noBusesYet');
  String get noDriversYet => _t('noDriversYet');
  String get noStudentsYet => _t('noStudentsYet');
  String get busStatusActive => _t('busStatusActive');
  String get busStatusInactive => _t('busStatusInactive');
  String get feePaid => _t('feePaid');
  String get feeUnpaidLabel => _t('feeUnpaidLabel');

  String studentsOnRoute(int count, String departure) {
    if (count == 1) {
      return _f('studentsOnRouteSingular', {'departure': departure});
    }
    return _f('studentsOnRoutePlural', {
      'n': '$count',
      'departure': departure,
    });
  }

  String capacityRoute(int capacity, String? routeName) => _f(
        'capacityRoute',
        {'capacity': '$capacity', 'route': routeName ?? noRoute},
      );

  String licenceBus(String licenceNo, String? busPlate) => _f(
        'licenceBus',
        {'licence': licenceNo, 'bus': busPlate ?? noBus},
      );

  String deleteTooltip(String label) => _f('deleteTooltip', {'label': label});

  String brandingTapToEdit(String tagline) =>
      _f('brandingTapToEdit', {'tagline': tagline});

  // -- Admin entry sheet --------------------------------------------------
  String get addBusTitle => _t('addBusTitle');
  String get editBusTitle => _t('editBusTitle');
  String get addDriverTitle => _t('addDriverTitle');
  String get editDriverTitle => _t('editDriverTitle');
  String get addStudentTitle => _t('addStudentTitle');
  String get editStudentTitle => _t('editStudentTitle');
  String get plateNumber => _t('plateNumber');
  String get capacitySeats => _t('capacitySeats');
  String get capacityMustBeNumber => _t('capacityMustBeNumber');
  String get capacityMustBeMoreThanZero => _t('capacityMustBeMoreThanZero');
  String get active => _t('active');
  String get inactiveBusesNote => _t('inactiveBusesNote');
  String get licenceNumber => _t('licenceNumber');
  String get assignedBus => _t('assignedBus');
  String get studentIdHint => _t('studentIdHint');
  String get passSerialOptional => _t('passSerialOptional');
  String get passSerialHint => _t('passSerialHint');
  String get semesterFeePaid => _t('semesterFeePaid');
  String get markPaidNote => _t('markPaidNote');
  String get fixFields => _t('fixFields');
  String get pickRoute => _t('pickRoute');

  // -- Admin reports ------------------------------------------------------
  String get shareReportCsv => _t('shareReportCsv');
  String get shareFailed => _t('shareFailed');
  String get boardings => _t('boardings');
  String get studentsBoarded => _t('studentsBoarded');
  String get onTimePercent => _t('onTimePercent');
  String get avgDelay => _t('avgDelay');
  String get reportsStayOnDevice => _t('reportsStayOnDevice');
  String get reportsStaySubtitle => _t('reportsStaySubtitle');
  String get attendanceByRoute => _t('attendanceByRoute');
  String get noBoardingRecords => _t('noBoardingRecords');
  String get delaysByRoute => _t('delaysByRoute');
  String get noTripsRecordedReports => _t('noTripsRecordedReports');
  String get zeroStudentsEnrolled => _t('zeroStudentsEnrolled');
  String get noStudentsEnrolledRoute => _t('noStudentsEnrolledRoute');

  String attendancePercentLine(
      int uniqueBoarded, int enrolled, double percent) {
    return _f('attendancePercentLine', {
      'unique': '$uniqueBoarded',
      'enrolled': '$enrolled',
      'percent': percent.toStringAsFixed(1),
    });
  }

  String boardingsLine(int count) => _f('boardingsLine', {'n': '$count'});

  String qrManualLine(int scans, int manual) => _f('qrManualLine', {
        'scans': '$scans',
        'manual': '$manual',
      });

  String tripsOnTimeLine(int trips, int onTimeTrips) =>
      _f('tripsOnTimeLine', {'trips': '$trips', 'onTime': '$onTimeTrips'});

  /// "Avg delay: 4.5 min • Worst delay: 12 min" — "—" where there is
  /// nothing to measure, instead of an invented figure.
  String avgWorstDelayLine(double? averageDelay, int? worstDelay) {
    final avg = averageDelay == null
        ? '—'
        : _f('avgDelayValue', {'value': averageDelay.toStringAsFixed(1)});
    final worst = worstDelay == null
        ? '—'
        : _f('worstDelayValue', {'value': '$worstDelay'});
    return _f('avgWorstDelayLine', {'avg': avg, 'worst': worst});
  }

  /// "4.5%" / "4.5٪", or "—" when there is nothing to measure.
  String onTimePercentValue(double? percent) {
    if (percent == null) return '—';
    return _f('onTimePercentValue', {'value': percent.toStringAsFixed(1)});
  }

  /// "4.5 min" / "4.5 منٹ", or "—" when there is nothing to measure.
  String avgDelayValue(double? averageDelay) {
    if (averageDelay == null) return '—';
    return _f('avgDelayValue', {'value': averageDelay.toStringAsFixed(1)});
  }

  // -- Announcements ------------------------------------------------------
  String get markAllRead => _t('markAllRead');
  String get noAnnouncementsFeed => _t('noAnnouncementsFeed');
  String get deleteAnnouncementTitle => _t('deleteAnnouncementTitle');
  String get announcementKindGeneral => _t('announcementKindGeneral');
  String get announcementKindDelay => _t('announcementKindDelay');
  String get announcementKindRouteChange => _t('announcementKindRouteChange');
  String get announcementKindUrgent => _t('announcementKindUrgent');
  String get postAnnouncementTitle => _t('postAnnouncementTitle');
  String get titleField => _t('titleField');
  String get titleHint => _t('titleHint');
  String get titleRequired => _t('titleRequired');
  String get messageField => _t('messageField');
  String get messageHint => _t('messageHint');
  String get messageRequired => _t('messageRequired');
  String get typeField => _t('typeField');
  String get allRoutes => _t('allRoutes');

  // -- Driver mode --------------------------------------------------------
  String get noRoutesAvailable => _t('noRoutesAvailable');
  String get scanPassQr => _t('scanPassQr');
  String get attendanceOnDeviceOnly => _t('attendanceOnDeviceOnly');
  String get board => _t('board');
  String get removeBoardingTitle => _t('removeBoardingTitle');

  String boardedOfTotal(int boarded, int total) => _f(
        'boardedOfTotal',
        {'boarded': '$boarded', 'total': '$total'},
      );

  String noStudentsForRoute(String routeName) =>
      _f('noStudentsForRoute', {'route': routeName});

  String boardedAt(String time) => _f('boardedAt', {'time': time});

  String removeBoardingBody(String name, String time) =>
      _f('removeBoardingBody', {'name': name, 'time': time});

  // -- Driver scan --------------------------------------------------------
  String get cameraUnavailableStudent => _t('cameraUnavailableStudent');
  String get pointCameraStudent => _t('pointCameraStudent');
  String get studentIdOrPassSerial => _t('studentIdOrPassSerial');
  String get studentIdOrPassHint => _t('studentIdOrPassHint');
  String get scanAnother => _t('scanAnother');
  String get notRecognised => _t('notRecognised');
  String get anotherRoute => _t('anotherRoute');

  String scanBoardingTitle(String routeName) =>
      _f('scanBoardingTitle', {'route': routeName});

  String boardedAtResult(String name, String time) =>
      _f('boardedAtResult', {'name': name, 'time': time});

  String alreadyBoarded(String name) => _f('alreadyBoarded', {'name': name});

  String alreadyBoardedAt(String name, String time) =>
      _f('alreadyBoardedAt', {'name': name, 'time': time});

  String wrongRoute(String name, String routeName, String currentRoute) =>
      _f('wrongRoute', {
        'name': name,
        'route': routeName,
        'currentRoute': currentRoute,
      });

  // -- University branding ------------------------------------------------
  String get universityBranding => _t('universityBranding');
  String get brandingIntro => _t('brandingIntro');
  String get universityName => _t('universityName');
  String get taglineHint => _t('taglineHint');
  String get brandColour => _t('brandColour');
  String get resetBrandingTitle => _t('resetBrandingTitle');
  String get resetBrandingBody => _t('resetBrandingBody');
  String get brandingSaved => _t('brandingSaved');
  String get brandingReset => _t('brandingReset');
  String get enterUniversityName => _t('enterUniversityName');
  String get universityNameTooLong => _t('universityNameTooLong');

  /// The display name of a brand colour key ('teal', 'navy', ...).
  String brandColorName(String key) {
    return switch (key) {
      'teal' => _t('brandColorTeal'),
      'navy' => _t('brandColorNavy'),
      'green' => _t('brandColorGreen'),
      'maroon' => _t('brandColorMaroon'),
      'plum' => _t('brandColorPlum'),
      _ => _t('brandColorTeal'),
    };
  }

  // -- Bus pass -----------------------------------------------------------
  String get setupPassIntro => _t('setupPassIntro');
  String get busRouteField => _t('busRouteField');
  String get semesterField => _t('semesterField');
  String get semesterFeeField => _t('semesterFeeField');
  String get feeStartsSample => _t('feeStartsSample');
  String get fillNameIdSemester => _t('fillNameIdSemester');
  String get enterSemesterFee => _t('enterSemesterFee');
  String get pickYourRoute => _t('pickYourRoute');
  String get createMyBusPass => _t('createMyBusPass');
  String get showCodeConductor => _t('showCodeConductor');
  String get removeBusPassTitle => _t('removeBusPassTitle');
  String get removeBusPassBody => _t('removeBusPassBody');
  String get removePass => _t('removePass');
  String get passRowStudent => _t('passRowStudent');
  String get passRowStudentId => _t('passRowStudentId');
  String get passRowRoute => _t('passRowRoute');
  String get passRowSemester => _t('passRowSemester');
  String get passRowSemesterFee => _t('passRowSemesterFee');
  String get passRowFee => _t('passRowFee');
  String get passRowValid => _t('passRowValid');
  String get passRowDaysLeft => _t('passRowDaysLeft');
  String get feeUnpaid => _t('feeUnpaid');
  String get renewPayFee => _t('renewPayFee');
  String get paySemesterFee => _t('paySemesterFee');
  String get passStatusActive => _t('passStatusActive');
  String get passStatusExpired => _t('passStatusExpired');
  String get passStatusPaid => _t('passStatusPaid');
  String get passStatusFeeUnpaid => _t('passStatusFeeUnpaid');
  String get notValidYet => _t('notValidYet');

  String feeAmount(int amount) => _f('feeAmount', {'amount': '$amount'});

  String feePaidVia(String method, String date) =>
      _f('feePaidVia', {'method': method, 'date': date});

  /// The payment methods a student can pick from when recording a
  /// payment. JazzCash and EasyPaisa are proper names and stay the same
  /// in Urdu; the other two are translated.
  List<String> get paymentMethods => <String>[
        _t('paymentMethodCash'),
        _t('paymentMethodBank'),
        _t('paymentMethodJazzCash'),
        _t('paymentMethodEasyPaisa'),
      ];

  // -- Fee payment --------------------------------------------------------
  String get amountPaid => _t('amountPaid');
  String get paidViaField => _t('paidViaField');
  String get recordFeeAsPaid => _t('recordFeeAsPaid');
  String get enterFeeAmount => _t('enterFeeAmount');
  String get paymentRecordsNote => _t('paymentRecordsNote');

  String feeRecordedUntil(String date) =>
      _f('feeRecordedUntil', {'date': date});

  String get passIssuedByOffice => _t('passIssuedByOffice');
  String get passSamplePreview => _t('passSamplePreview');
  String get passSampleWatermark => _t('passSampleWatermark');
  String get passStatusSample => _t('passStatusSample');
  String get passStatusNotIssued => _t('passStatusNotIssued');
  String get passLegacyNote => _t('passLegacyNote');
  String get issuePassTitle => _t('issuePassTitle');
  String get issuePassIntro => _t('issuePassIntro');
  String get issuePassButton => _t('issuePassButton');
  String get feePaidToggle => _t('feePaidToggle');
  String get receiptNoField => _t('receiptNoField');
  String get revokePass => _t('revokePass');
  String get revokePassTitle => _t('revokePassTitle');
  String get revokePassBody => _t('revokePassBody');
  String get feePaidToggleLabel => _t('feePaidToggle');
  String get passSyncSynced => _t('passSyncSynced');
  String get passSyncLocal => _t('passSyncLocal');
  String get passSyncFailed => _t('passSyncFailed');
  String get passRowIssuedBy => _t('passRowIssuedBy');
  String get passRowReceipt => _t('passRowReceipt');
  String get passRowSync => _t('passRowSync');
  String get transportOfficeIssuer => _t('transportOfficeIssuer');
  String get scanPassSample => _t('scanPassSample');
  String get scanPassTampered => _t('scanPassTampered');
  String get scanPassNotIssued => _t('scanPassNotIssued');

  String passIssuedSnack(String id) => _f('passIssuedSnack', {'id': id});

  String scanPassValid(String name, String route, String date) =>
      _f('scanPassValid', {'name': name, 'route': route, 'date': date});

  String scanPassExpired(String date) => _f('scanPassExpired', {'date': date});

  String get demoLabel => _t('demoLabel');
  String get haveVerificationCode => _t('haveVerificationCode');
  String get haveVerificationCodeBody => _t('haveVerificationCodeBody');
  String get verifyDemoOk => _t('verifyDemoOk');
  String get demoUseTicketCode => _t('demoUseTicketCode');
  String get demoResetTicket => _t('demoResetTicket');
  String get demoTicketResetDone => _t('demoTicketResetDone');
  String get verifiedBanner => _t('verifiedBanner');
  String get verifiedSampleBanner => _t('verifiedSampleBanner');
  String get setupAdminName => _t('setupAdminName');
  String get setupAdminEmail => _t('setupAdminEmail');
  String get setupAdminNote => _t('setupAdminNote');
  String get demoParentCodeHint => _t('demoParentCodeHint');
  String get setupStepUniversity => _t('setupStepUniversity');
  String get setupStepAdmin => _t('setupStepAdmin');
  String get setupNext => _t('setupNext');
  String get setupBack => _t('setupBack');
  String get roleTitle => _t('roleTitle');
  String get roleBody => _t('roleBody');
  String get roleAdminSetup => _t('roleAdminSetup');
  String get roleAdminSetupBody => _t('roleAdminSetupBody');
  String get verifyBackToRoles => _t('verifyBackToRoles');
  String get demoGuideTitle => _t('demoGuideTitle');
  String get demoGuideBody => _t('demoGuideBody');
  String get demoGuideInvite => _t('demoGuideInvite');
  String get demoGuidePass => _t('demoGuidePass');
  String get demoGuideTicket => _t('demoGuideTicket');
  String get demoGuideStudent => _t('demoGuideStudent');
  String get demoGuideTeacher => _t('demoGuideTeacher');
  String get demoGuideParent => _t('demoGuideParent');
  String get demoGuideSetup => _t('demoGuideSetup');
  String get demoGuideRoute => _t('demoGuideRoute');
  String get demoBanner => _t('demoBanner');
  String get demoRoleTitle => _t('demoRoleTitle');
  String get demoRoleBody => _t('demoRoleBody');
  String get verifiedRoleNote => _t('verifiedRoleNote');
  String get enterAnotherCode => _t('enterAnotherCode');
  String get scanNotVerificationCode => _t('scanNotVerificationCode');
  String get verifyTitle => _t('verifyTitle');
  String get verifyBody => _t('verifyBody');
  String get verifyCodeField => _t('verifyCodeField');
  String get verifyIdField => _t('verifyIdField');
  String get verifyButton => _t('verifyButton');
  String get verifyFillBoth => _t('verifyFillBoth');
  String get verifyErrorBadFormat => _t('verifyErrorBadFormat');
  String get verifyErrorNotFound => _t('verifyErrorNotFound');
  String get verifyErrorExpired => _t('verifyErrorExpired');
  String get verifyErrorUsed => _t('verifyErrorUsed');
  String get verifyErrorRevoked => _t('verifyErrorRevoked');
  String get verifyErrorMismatch => _t('verifyErrorMismatch');
  String get verifyErrorOffline => _t('verifyErrorOffline');
  String get verifyBootstrapNote => _t('verifyBootstrapNote');
  String get verifyDemoInstead => _t('verifyDemoInstead');
  String get invitesTitle => _t('invitesTitle');
  String get invitesIntro => _t('invitesIntro');
  String get invitesDemoNote => _t('invitesDemoNote');
  String get inviteRoleField => _t('inviteRoleField');
  String get inviteIdentifierField => _t('inviteIdentifierField');
  String get inviteCreateButton => _t('inviteCreateButton');
  String get inviteFillIdentifier => _t('inviteFillIdentifier');
  String get invitesListTitle => _t('invitesListTitle');
  String get invitesEmpty => _t('invitesEmpty');
  String get adminVerificationCodes => _t('adminVerificationCodes');
  String get adminVerificationCodesBody => _t('adminVerificationCodesBody');
  String get inviteExpiryField => _t('inviteExpiryField');
  String inviteExpiryDays(int days) =>
      _t('inviteExpiryDays').replaceAll('{days}', '$days');
  String get inviteFilterAll => _t('inviteFilterAll');
  String get inviteFilterActive => _t('inviteFilterActive');
  String get inviteFilterUsed => _t('inviteFilterUsed');
  String get inviteFilterExpired => _t('inviteFilterExpired');
  String get inviteCopyCode => _t('inviteCopyCode');
  String get inviteCodeCopied => _t('inviteCodeCopied');
  String get inviteRegenerate => _t('inviteRegenerate');
  String inviteRedeemedBy(String who, String date) => _t('inviteRedeemedBy')
      .replaceAll('{who}', who)
      .replaceAll('{date}', date);
  String inviteCreatedOn(String date) =>
      _t('inviteCreatedOn').replaceAll('{date}', date);
  String get inviteStatusActive => _t('inviteStatusActive');
  String get inviteStatusRedeemed => _t('inviteStatusRedeemed');
  String get inviteStatusExpired => _t('inviteStatusExpired');
  String get inviteStatusRevoked => _t('inviteStatusRevoked');
  String get inviteShare => _t('inviteShare');
  String get inviteRevoke => _t('inviteRevoke');
  String get inviteCopied => _t('inviteCopied');

  String inviteCreated(String code) => _f('inviteCreated', {'code': code});
  String inviteExpires(String date) => _f('inviteExpires', {'date': date});

  String get roleTeacher => _t('roleTeacher');
  String get roleTeacherBody => _t('roleTeacherBody');
  String get myTicket => _t('myTicket');
  String get tripTickets => _t('tripTickets');
  String get ticketRotatesNote => _t('ticketRotatesNote');
  String get ticketUsed => _t('ticketUsed');
  String get ticketActive => _t('ticketActive');
  String get ticketNoneYet => _t('ticketNoneYet');
  String get ticketAllotTitle => _t('ticketAllotTitle');
  String get ticketAllotButton => _t('ticketAllotButton');
  String get ticketVerifyBoarding => _t('ticketVerifyBoarding');
  String get ticketDeny => _t('ticketDeny');
  String get ticketVerified => _t('ticketVerified');
  String get ticketDenied => _t('ticketDenied');
  String get scanTicketExpiredScreenshot => _t('scanTicketExpiredScreenshot');
  String get scanTicketSample => _t('scanTicketSample');
  String get scanTicketValid => _t('scanTicketValid');
  String get duplicateAlertsTitle => _t('duplicateAlertsTitle');
  String get myRouteOnly => _t('myRouteOnly');
  String get etaUnavailable => _t('etaUnavailable');
  String get nextStop => _t('nextStop');
  String get noAllottedRoute => _t('noAllottedRoute');

  String ticketNewCodeIn(int seconds) =>
      _f('ticketNewCodeIn', {'seconds': '$seconds'});
  String ticketPaymentPaid(int amount) =>
      _f('ticketPaymentPaid', {'amount': '$amount'});
  String ticketPaymentUnpaid(int amount) =>
      _f('ticketPaymentUnpaid', {'amount': '$amount'});
  String ticketSeat(String seat) => _f('ticketSeat', {'seat': seat});
  String ticketAllotted(String id) => _f('ticketAllotted', {'id': id});
  String scanTicketAlreadyUsed(String by, String time) =>
      _f('scanTicketAlreadyUsed', {'by': by, 'time': time});
  String scanTicketDuplicateAlert(String name, String id, String time) =>
      _f('scanTicketDuplicateAlert', {'name': name, 'id': id, 'time': time});
  String scanTicketUnpaidWarning(int amount) =>
      _f('scanTicketUnpaidWarning', {'amount': '$amount'});
  String etaMinutes(int minutes) => _f('etaMinutes', {'minutes': '$minutes'});

  String get setupTitle => _t('setupTitle');
  String get setupBody => _t('setupBody');
  String get setupUniversityName => _t('setupUniversityName');
  String get setupCity => _t('setupCity');
  String get setupCampus => _t('setupCampus');
  String get setupBrandColour => _t('setupBrandColour');
  String get setupCreateButton => _t('setupCreateButton');
  String get setupFillAll => _t('setupFillAll');
  String get setupEntry => _t('setupEntry');
  String get parentLinkNote => _t('parentLinkNote');
  String get parentLinkEnter => _t('parentLinkEnter');
  String get parentLinkButton => _t('parentLinkButton');
  String get parentLinkOk => _t('parentLinkOk');
  String get parentLinkError => _t('parentLinkError');
  String get parentLinkRegenerate => _t('parentLinkRegenerate');
  String setupCreated(String name, String code) =>
      _f('setupCreated', {'name': name, 'code': code});
  String parentLinkCode(String code) => _f('parentLinkCode', {'code': code});

  // -- Live map -----------------------------------------------------------
  String get locationUnavailableTitle => _t('locationUnavailableTitle');
  String get locationPermissionOff => _t('locationPermissionOff');
  String get locationServicesOff => _t('locationServicesOff');
  String get noGpsFixYet => _t('noGpsFixYet');
  String get mapScopeNote => _t('mapScopeNote');
  String get youOnTheBus => _t('youOnTheBus');
  String get zoomIn => _t('zoomIn');
  String get zoomOut => _t('zoomOut');
  String get centreOnMe => _t('centreOnMe');
  String get followMe => _t('followMe');
  String get waitingFirstFix => _t('waitingFirstFix');

  String gpsFixesTrail(int count) {
    if (count == 1) return _t('gpsFixesTrailSingular');
    return _f('gpsFixesTrailPlural', {'n': '$count'});
  }

  // -- QR ticket ----------------------------------------------------------
  String get ticketRowJourney => _t('ticketRowJourney');
  String get ticketRowDate => _t('ticketRowDate');
  String get ticketRowSeat => _t('ticketRowSeat');

  // -- QR scan ------------------------------------------------------------
  String get scanTicket => _t('scanTicket');
  String get cameraUnavailableTicket => _t('cameraUnavailableTicket');
  String get pointCameraTicket => _t('pointCameraTicket');
  String get ticketCode => _t('ticketCode');
  String get ticketCodeHint => _t('ticketCodeHint');
  String get alreadyUsed => _t('alreadyUsed');
  String get unknownCode => _t('unknownCode');
  String get badFormat => _t('badFormat');

  String validTicket(String routeName, String seat) =>
      _f('validTicket', {'route': routeName, 'seat': seat});

  // -- Trip tracking ------------------------------------------------------
  String get gpsLive => _t('gpsLive');
  String get gpsDeniedManual => _t('gpsDeniedManual');
  String get gpsOffManual => _t('gpsOffManual');
  String get gpsServicesOffManual => _t('gpsServicesOffManual');
  String get gpsUnavailableManual => _t('gpsUnavailableManual');
  String get startingGps => _t('startingGps');
  String get distanceTravelled => _t('distanceTravelled');
  String get gpsFixes => _t('gpsFixes');
  String get elapsed => _t('elapsed');
  String get iveArrived => _t('iveArrived');
  String get recording => _t('recording');
  String get arrivalNote => _t('arrivalNote');
  String get arrivedSafely => _t('arrivedSafely');
  String get parentAlertSent => _t('parentAlertSent');
  String get parentAlertRecorded => _t('parentAlertRecorded');

  String scheduledDeparture(String label) =>
      _f('scheduledDeparture', {'label': label});

  String arrivedAt(String label) => _f('arrivedAt', {'label': label});

  String delayRecorded(int minutes, String schedule) => _f(
        'delayRecorded',
        {'minutes': '$minutes', 'schedule': schedule},
      );

  String get tagline => _t('tagline');
  String get taglineUrdu => _t('taglineUrdu');
  String get navHome => _t('navHome');
  String get navLiveTrack => _t('navLiveTrack');
  String get navRoutes => _t('navRoutes');
  String get navAlerts => _t('navAlerts');
  String get navMore => _t('navMore');
  String get continueWithGoogle => _t('continueWithGoogle');
  String get continueAsGuest => _t('continueAsGuest');
  String get guestDemoNote => _t('guestDemoNote');
  String get signInTitle => _t('signInTitle');
  String get signInBody => _t('signInBody');
  String get googleSetupNotice => _t('googleSetupNotice');
  String get signInFailed => _t('signInFailed');
  String get orSignInWithEmail => _t('orSignInWithEmail');
  String get emailField => _t('emailField');
  String get emailHint => _t('emailHint');
  String get passwordField => _t('passwordField');
  String get signInButton => _t('signInButton');
  String get createAccountButton => _t('createAccountButton');
  String get noAccountCreate => _t('noAccountCreate');
  String get haveAccountSignIn => _t('haveAccountSignIn');
  String get forgotPassword => _t('forgotPassword');
  String get passwordResetSent => _t('passwordResetSent');
  String get enterEmailForReset => _t('enterEmailForReset');
  String get invalidEmailMessage => _t('invalidEmailMessage');
  String get passwordTooShort => _t('passwordTooShort');
  String get showPassword => _t('showPassword');
  String get hidePassword => _t('hidePassword');
  String get googleRedirecting => _t('googleRedirecting');
  String get authErrorCancelled => _t('authErrorCancelled');
  String get authErrorPopup => _t('authErrorPopup');
  String get authErrorUnauthorizedDomain => _t('authErrorUnauthorizedDomain');
  String get authErrorInvalidCredential => _t('authErrorInvalidCredential');
  String get authErrorUserNotFound => _t('authErrorUserNotFound');
  String get authErrorEmailInUse => _t('authErrorEmailInUse');
  String get authErrorAccountExistsDifferent =>
      _t('authErrorAccountExistsDifferent');
  String get authErrorWeakPassword => _t('authErrorWeakPassword');
  String get authErrorInvalidEmail => _t('authErrorInvalidEmail');
  String get authErrorNetwork => _t('authErrorNetwork');
  String get authErrorProviderDisabled => _t('authErrorProviderDisabled');
  String get authErrorTooManyRequests => _t('authErrorTooManyRequests');
  String get authErrorUserDisabled => _t('authErrorUserDisabled');
  String get authErrorNotConfigured => _t('authErrorNotConfigured');
  String get authErrorUnknown => _t('authErrorUnknown');
  String signedInAs(String name) => _f('signedInAs', {'name': name});
  String get guestUser => _t('guestUser');
  String get signOut => _t('signOut');
  String get backLabel => _t('backLabel');
  String get chooseRole => _t('chooseRole');
  String get chooseRoleBody => _t('chooseRoleBody');
  String get roleStudent => _t('roleStudent');
  String get roleStudentBody => _t('roleStudentBody');
  String get roleParent => _t('roleParent');
  String get roleParentBody => _t('roleParentBody');
  String get roleDriver => _t('roleDriver');
  String get roleDriverBody => _t('roleDriverBody');
  String get roleOffice => _t('roleOffice');
  String get roleOfficeBody => _t('roleOfficeBody');
  String get changeRole => _t('changeRole');
  String get yourRole => _t('yourRole');
  String get dashboardTitle => _t('dashboardTitle');
  String get liveNow => _t('liveNow');
  String get nextDepartures => _t('nextDepartures');
  String get quickActions => _t('quickActions');
  String get boardedToday => _t('boardedToday');
  String get unreadAlerts => _t('unreadAlerts');
  String get howItWorks => _t('howItWorks');
  String get howStep1 => _t('howStep1');
  String get howStep1Body => _t('howStep1Body');
  String get howStep2 => _t('howStep2');
  String get howStep2Body => _t('howStep2Body');
  String get howStep3 => _t('howStep3');
  String get howStep3Body => _t('howStep3Body');
  String get forStudents => _t('forStudents');
  String get forStudentsBody => _t('forStudentsBody');
  String get forParents => _t('forParents');
  String get forParentsBody => _t('forParentsBody');
  String get forUniversity => _t('forUniversity');
  String get forUniversityBody => _t('forUniversityBody');
  String get searchRoutes => _t('searchRoutes');
  String get sampleOnly => _t('sampleOnly');
  String get yourRoutesOnly => _t('yourRoutesOnly');
  String get noRoutesFound => _t('noRoutesFound');
  String get routeDetail => _t('routeDetail');
  String get departureTime => _t('departureTime');
  String get expectedDelay => _t('expectedDelay');
  String get fromLabel => _t('fromLabel');
  String get toLabel => _t('toLabel');
  String get alertsCentre => _t('alertsCentre');
  String get noAlerts => _t('noAlerts');
  String get noAlertsBody => _t('noAlertsBody');
  String delayAlertTitle(String route) =>
      _f('delayAlertTitle', {'route': route});
  String delayAlertBody(int n) => _f('delayAlertBody', {'n': '$n'});
  String get infoSeverity => _t('infoSeverity');
  String get delaySeverity => _t('delaySeverity');
  String get emergencySeverity => _t('emergencySeverity');
  String get alertsIntro => _t('alertsIntro');
  String get speed => _t('speed');
  String get accuracy => _t('accuracy');
  String get lastUpdated => _t('lastUpdated');
  String get trailDistance => _t('trailDistance');
  String get shareMyLocation => _t('shareMyLocation');
  String shareLocationText(String link) =>
      _f('shareLocationText', {'link': link});
  String get locationCopied => _t('locationCopied');
  String get liveBuses => _t('liveBuses');
  String get noLiveBuses => _t('noLiveBuses');
  String get busSharingNote => _t('busSharingNote');
  String get startSharingBus => _t('startSharingBus');
  String get stopSharingBus => _t('stopSharingBus');
  String sharingBusFor(String route) => _f('sharingBusFor', {'route': route});
  String get chooseRouteToShare => _t('chooseRouteToShare');
  String get driverNameLabel => _t('driverNameLabel');
  String staleBus(int n) => _f('staleBus', {'n': '$n'});
  String liveBusFresh(int n) => _f('liveBusFresh', {'n': '$n'});
  String get updatedJustNow => _t('updatedJustNow');
  String get metres => _t('metres');
  String get km => _t('km');
  String get kmh => _t('kmh');
  String get aboutHumrah => _t('aboutHumrah');
  String get safetyPrivacy => _t('safetyPrivacy');
  String get helpFaq => _t('helpFaq');
  String get contactOffice => _t('contactOffice');
  String get moreTitle => _t('moreTitle');
  String get aboutBody => _t('aboutBody');
  String get aboutBenefitsTitle => _t('aboutBenefitsTitle');
  String get aboutBenefit1 => _t('aboutBenefit1');
  String get aboutBenefit2 => _t('aboutBenefit2');
  String get aboutBenefit3 => _t('aboutBenefit3');
  String get aboutBenefit4 => _t('aboutBenefit4');
  String get pilotTitle => _t('pilotTitle');
  String get pilotBody => _t('pilotBody');
  String get safetyBody => _t('safetyBody');
  String get privacyBody => _t('privacyBody');
  String get faqQ1 => _t('faqQ1');
  String get faqA1 => _t('faqA1');
  String get faqQ2 => _t('faqQ2');
  String get faqA2 => _t('faqA2');
  String get faqQ3 => _t('faqQ3');
  String get faqA3 => _t('faqA3');
  String get faqQ4 => _t('faqQ4');
  String get faqA4 => _t('faqA4');
  String get contactBody => _t('contactBody');
  String get versionLabel => _t('versionLabel');
  String get back => _t('back');
  String get close => _t('close');
  String get installApp => _t('installApp');
  String get installAppTitle => _t('installAppTitle');
  String get installAppBody => _t('installAppBody');
  String get installChromeTitle => _t('installChromeTitle');
  String get installChromeBody => _t('installChromeBody');
  String get installIphoneTitle => _t('installIphoneTitle');
  String get installIphoneBody => _t('installIphoneBody');
  String get roleGateOfficeTitle => _t('roleGateOfficeTitle');
  String get roleGateDriverTitle => _t('roleGateDriverTitle');
  String get roleGateBody => _t('roleGateBody');
  String get shareLiveLocation => _t('shareLiveLocation');
  String get sharingNeedsSignIn => _t('sharingNeedsSignIn');
  String get signInToShare => _t('signInToShare');
  String lastSentAt(String time) => _f('lastSentAt', {'time': time});
  String get sharingWaitingGps => _t('sharingWaitingGps');
  String get sharingLocationOff => _t('sharingLocationOff');
  String get shareNeedsLocation => _t('shareNeedsLocation');
  String scheduledAt(String label) => _f('scheduledAt', {'label': label});
  String get sampleTicket => _t('sampleTicket');
  String get sampleTicketNote => _t('sampleTicketNote');
  String get emergencyNumbers => _t('emergencyNumbers');
  String get emergencyRescue => _t('emergencyRescue');
  String get emergencyPolice => _t('emergencyPolice');
  String get emergencyEdhi => _t('emergencyEdhi');
  String get tapToCall => _t('tapToCall');
  String get stopsLabel => _t('stopsLabel');
  String get driverAndBus => _t('driverAndBus');
  String get driverAssignedByOffice => _t('driverAssignedByOffice');
  String get enterCodeManually => _t('enterCodeManually');
  String get contactHoursTitle => _t('contactHoursTitle');
  String get contactHoursBody => _t('contactHoursBody');
  String get contactDetailsNote => _t('contactDetailsNote');
  String get openAnnouncements => _t('openAnnouncements');
  String get myProfile => _t('myProfile');

  String get registerTitle => _t('registerTitle');
  String get fullNameField => _t('fullNameField');
  String get nameRequired => _t('nameRequired');
  String get cnicField => _t('cnicField');
  String get cnicHint => _t('cnicHint');
  String get cnicInvalid => _t('cnicInvalid');
  String get confirmPasswordField => _t('confirmPasswordField');
  String get passwordsDoNotMatch => _t('passwordsDoNotMatch');
  String get dontHaveAccount => _t('dontHaveAccount');
  String get registerLink => _t('registerLink');
  String get alreadyHaveAccount => _t('alreadyHaveAccount');
  String get signInLink => _t('signInLink');
  String get orDivider => _t('orDivider');
  String get tripsTitle => _t('tripsTitle');
  String get myTrip => _t('myTrip');
  String get createTrip => _t('createTrip');
  String get editTrip => _t('editTrip');
  String get saveTrip => _t('saveTrip');
  String get cancelTrip => _t('cancelTrip');
  String get completeTrip => _t('completeTrip');
  String get tripDestination => _t('tripDestination');
  String get tripPurpose => _t('tripPurpose');
  String get tripDate => _t('tripDate');
  String get returnTime => _t('returnTime');
  String get tripRouteName => _t('tripRouteName');
  String get tripFrom => _t('tripFrom');
  String get tripTo => _t('tripTo');
  String get tripStops => _t('tripStops');
  String get tripBus => _t('tripBus');
  String get assignPerson => _t('assignPerson');
  String get personName => _t('personName');
  String get personIdOrEmail => _t('personIdOrEmail');
  String get assignAndCode => _t('assignAndCode');
  String get tripCodes => _t('tripCodes');
  String get assignedPeople => _t('assignedPeople');
  String get noTripsYet => _t('noTripsYet');
  String get noTripsBody => _t('noTripsBody');
  String get tripActive => _t('tripActive');
  String get tripCancelled => _t('tripCancelled');
  String get tripCompleted => _t('tripCompleted');
  String get removeAssignment => _t('removeAssignment');
  String get regenerateCode => _t('regenerateCode');
  String get revokeCode => _t('revokeCode');
  String get codeRevoked => _t('codeRevoked');
  String get parentCodeForStudent => _t('parentCodeForStudent');
  String get wrongTripTicket => _t('wrongTripTicket');
  String get shareTripLocation => _t('shareTripLocation');
  String get verifyTripTickets => _t('verifyTripTickets');
  String get viewMyTicket => _t('viewMyTicket');
  String get tripSaved => _t('tripSaved');
  String get personAssigned => _t('personAssigned');
  String get seatField => _t('seatField');
  String get paymentAmountField => _t('paymentAmountField');
  String get feePaidField => _t('feePaidField');
  String get codeStatusActive => _t('codeStatusActive');
  String get codeStatusRedeemed => _t('codeStatusRedeemed');
  String get codeStatusRevoked => _t('codeStatusRevoked');
  String get adminTripsBody => _t('adminTripsBody');
  String get yourTripBody => _t('yourTripBody');
  String get fillTripFields => _t('fillTripFields');
  String get fillPersonFields => _t('fillPersonFields');

  String distanceTravelledSummary(String distance, int fixes) => _f(
        'distanceTravelledSummary',
        {'distance': distance, 'fixes': '$fixes'},
      );
}

/// Holds the app's language and notifies the widget tree when it changes.
///
/// The choice is stored in SharedPreferences under [storageKey] and
/// reloaded on the next launch. An unknown or corrupt stored value falls
/// back to English, so a bad write can never leave the app without a
/// language.
class LanguageService extends ChangeNotifier {
  LanguageService({
    AppLanguage initial = AppLanguage.english,
    SharedPreferences? prefs,
  })  : _language = initial,
        _prefs = prefs;

  /// Loads the saved language (English when nothing valid is stored) and
  /// returns a service ready to hand to the app. Also syncs
  /// [AppLocalizations.current] so model label getters and notification
  /// text — which have no [BuildContext] — read the same language.
  static Future<LanguageService> load() async {
    final prefs = await SharedPreferences.getInstance();
    final language = AppLanguage.fromCode(prefs.getString(storageKey)) ??
        AppLanguage.english;
    AppLocalizations.setCurrent(language);
    return LanguageService(initial: language, prefs: prefs);
  }

  static const String storageKey = 'saferide_language_v1';

  AppLanguage _language;
  final SharedPreferences? _prefs;

  AppLanguage get language => _language;

  AppLocalizations get localizations => AppLocalizations(_language);

  /// Switches the whole app to [language] immediately and persists the
  /// choice. A no-op when the language is already active.
  Future<void> setLanguage(AppLanguage language) async {
    if (language == _language) return;
    _language = language;
    AppLocalizations.setCurrent(language);
    notifyListeners();
    await _prefs?.setString(storageKey, language.code);
  }
}
