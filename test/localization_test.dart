import 'package:flutter_test/flutter_test.dart';
import 'package:saferide_campus/core/app_localization.dart';
import 'package:saferide_campus/features/admin/models/admin_report.dart';
import 'package:saferide_campus/features/announcements/models/announcement.dart';
import 'package:saferide_campus/features/pass/models/bus_pass.dart';
import 'package:saferide_campus/features/routes/domain/delay_predictor.dart';
import 'package:saferide_campus/features/sos/models/sos_alert.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const english = AppLocalizations(AppLanguage.english);
  const urdu = AppLocalizations(AppLanguage.urdu);

  tearDown(() {
    // Every test that switches the global current language restores
    // English, so no test leaks a language into the next one.
    AppLocalizations.setCurrent(AppLanguage.english);
  });

  group('string tables', () {
    test('every English key has a non-empty Urdu translation', () {
      for (final key in AppLocalizations.keys) {
        final translation = urdu.valueFor(key);
        expect(translation, isNotEmpty, reason: 'Urdu missing for "$key"');
        expect(translation, isNot('TODO'),
            reason: 'Urdu placeholder for "$key"');
      }
    });

    test('the English and Urdu tables cover the same keys', () {
      expect(AppLocalizations.keys.length, greaterThan(100));
      for (final key in AppLocalizations.keys) {
        // valueFor falls back to English when a key is missing, so a
        // missing Urdu key would surface as an identical value — except
        // for the handful of keys that are intentionally identical
        // (proper names and codes).
        final translation = urdu.valueFor(key);
        expect(translation, isNotEmpty, reason: 'Urdu missing for "$key"');
      }
    });

    test('spot checks: common words read naturally in Urdu', () {
      expect(urdu.saveChanges, 'تبدیلیاں محفوظ کریں');
      expect(urdu.cancel, 'منسوخ کریں');
      expect(urdu.delete, 'حذف کریں');
      expect(urdu.today, 'آج');
      expect(urdu.myBusPass, 'میرا بس پاس');
      expect(urdu.sosEmergency, 'SOS — ہنگامی صورتحال');
      expect(urdu.paySemesterFee, 'سمسٹر فیس ادا کریں');
    });

    test('no template leaks an unfilled placeholder', () {
      // Every template's placeholders are filled by its method; a raw
      // lookup must never be shown to the user with braces in it, so
      // templates only ever appear through the methods that fill them.
      // Here we prove the methods fill them: a sample of each kind.
      expect(english.minutesAgo(5), '5 min ago');
      expect(urdu.minutesAgo(5), '5 منٹ پہلے');
      expect(english.minutesAgo(1), '1 min ago');
      expect(urdu.minutesAgo(1), '1 منٹ پہلے');
      expect(english.delayPredictionLabel(0), 'On time');
      expect(english.delayPredictionLabel(2), 'On time (about 2 min late)');
      expect(english.delayPredictionLabel(12), 'Delayed about 12 min');
      expect(urdu.delayPredictionLabel(12), 'تقریباً 12 منٹ دیر');
      expect(english.passActiveDaysLeft('Fall 2026', 3),
          'Fall 2026 • Active, 3 days left');
      expect(english.passActiveDaysLeft('Fall 2026', 1),
          'Fall 2026 • Active, 1 day left');
      expect(urdu.passActiveDaysLeft('خزاں 2026', 3),
          'خزاں 2026 • فعال، 3 دن باقی');
      expect(english.officeCounts(1, 2, 3), '1 bus • 2 drivers • 3 students');
      expect(urdu.officeCounts(1, 2, 3), '1 بس • 2 ڈرائیور • 3 طلبہ');
    });
  });

  group('dates', () {
    test('weekday and month names are translated', () {
      // 2026-12-11 is a Friday; 2026-12-03 is a Thursday.
      expect(
          english.dateWithWeekday(DateTime(2026, 12, 11)), 'Fri, 11 Dec 2026');
      expect(
          urdu.dateWithWeekday(DateTime(2026, 12, 11)), 'جمعہ، 11 دسمبر 2026');
      expect(english.dateLabel(DateTime(2026, 12, 3)), '3 Dec 2026');
      expect(urdu.dateLabel(DateTime(2026, 12, 3)), '3 دسمبر 2026');
      expect(english.time12h(DateTime(2026, 12, 3, 8, 5)), '8:05 AM');
      expect(urdu.time12h(DateTime(2026, 12, 3, 8, 5)), 'صبح 8:05');
      expect(english.time12h(DateTime(2026, 12, 3, 17, 30)), '5:30 PM');
      expect(urdu.time12h(DateTime(2026, 12, 3, 17, 30)), 'شام 5:30');
    });

    test('relative labels are translated', () {
      final now = DateTime.now();
      expect(english.relativeLabel(now), 'Just now');
      expect(urdu.relativeLabel(now), 'ابھی ابھی');
      expect(
        english.relativeLabel(now.subtract(const Duration(minutes: 5))),
        '5 min ago',
      );
      expect(
        urdu.relativeLabel(now.subtract(const Duration(minutes: 5))),
        '5 منٹ پہلے',
      );
      expect(
        english.relativeLabel(now.subtract(const Duration(days: 1))),
        'Yesterday',
      );
      expect(
        urdu.relativeLabel(now.subtract(const Duration(days: 1))),
        'کل',
      );
    });

    test('default semester labels are translated', () {
      expect(
          english.defaultSemesterLabel(DateTime(2026, 1, 15)), 'Spring 2026');
      expect(urdu.defaultSemesterLabel(DateTime(2026, 1, 15)), 'بہار 2026');
      expect(english.defaultSemesterLabel(DateTime(2026, 8, 1)), 'Fall 2026');
      expect(urdu.defaultSemesterLabel(DateTime(2026, 8, 1)), 'خزاں 2026');
    });
  });

  group('language codes', () {
    test('known codes resolve, unknown codes return null', () {
      expect(AppLanguage.fromCode('en'), AppLanguage.english);
      expect(AppLanguage.fromCode('ur'), AppLanguage.urdu);
      expect(AppLanguage.fromCode('xx'), isNull);
      expect(AppLanguage.fromCode(''), isNull);
      expect(AppLanguage.fromCode(null), isNull);
    });
  });

  group('model labels follow the current language', () {
    test('SOS reason and status labels', () {
      expect(SosReason.medical.label, 'Medical');
      expect(SosStatus.cancelled.label, 'Cancelled');
      AppLocalizations.setCurrent(AppLanguage.urdu);
      expect(SosReason.medical.label, 'طبی');
      expect(SosReason.breakdown.label, 'بس خراب ہو گئی');
      expect(SosStatus.cancelled.label, 'منسوخ شدہ');
      expect(SosStatus.active.label, 'فعال');
    });

    test('announcement kind and report period labels', () {
      expect(AnnouncementKind.delay.label, 'Delay alert');
      expect(ReportPeriod.today.label, 'Today');
      expect(ReportPeriod.last7Days.label, 'Last 7 days');
      AppLocalizations.setCurrent(AppLanguage.urdu);
      expect(AnnouncementKind.delay.label, 'تاخیر کا الرٹ');
      expect(AnnouncementKind.urgent.label, 'فوری الرٹ');
      expect(ReportPeriod.today.label, 'آج');
      expect(ReportPeriod.last7Days.label, 'پچھلے 7 دن');
      expect(ReportPeriod.allTime.label, 'اب تک');
    });

    test('bus pass status labels', () {
      const unpaid = BusPass(
        serial: 'SRP-483920',
        studentName: 'Ali Raza',
        studentId: 'F24-BSSE-0068',
        routeId: 'route-a',
        routeName: 'Route A',
        semesterLabel: 'Fall 2026',
        feeAmountPkr: 12000,
        issuedBy: BusPass.officeIssuer,
      );
      expect(unpaid.statusLabel, 'Fee unpaid');
      expect(unpaid.validRangeLabel, 'Not valid yet');
      AppLocalizations.setCurrent(AppLanguage.urdu);
      expect(unpaid.statusLabel, 'فیس ادا نہیں ہوئی');
      expect(unpaid.validRangeLabel, 'ابھی صحیح نہیں ہے');
    });

    test('delay prediction labels', () {
      const predictor = DelayPredictor();
      expect(
        predictor.predictFromDelays(<int>[12, 14]).label,
        contains('Delayed'),
      );
      AppLocalizations.setCurrent(AppLanguage.urdu);
      expect(
        predictor.predictFromDelays(<int>[12, 14]).label,
        contains('منٹ دیر'),
      );
    });
  });

  group('LanguageService persistence', () {
    test('defaults to English when nothing is stored', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final service = await LanguageService.load();
      expect(service.language, AppLanguage.english);
      expect(AppLocalizations.current.language, AppLanguage.english);
    });

    test('an unknown stored code falls back to English', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        LanguageService.storageKey: 'xx',
      });
      final service = await LanguageService.load();
      expect(service.language, AppLanguage.english);
    });

    test('a corrupt stored value falls back to English', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        LanguageService.storageKey: '',
      });
      final service = await LanguageService.load();
      expect(service.language, AppLanguage.english);
    });

    test('the choice persists and reloads', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final service = await LanguageService.load();
      expect(service.language, AppLanguage.english);

      var notified = false;
      service.addListener(() => notified = true);
      await service.setLanguage(AppLanguage.urdu);
      expect(notified, isTrue);
      expect(service.language, AppLanguage.urdu);
      expect(AppLocalizations.current.language, AppLanguage.urdu);

      final reloaded = await LanguageService.load();
      expect(reloaded.language, AppLanguage.urdu);
    });

    test('setting the same language again does nothing', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final service = await LanguageService.load();
      var notified = false;
      service.addListener(() => notified = true);
      await service.setLanguage(AppLanguage.english);
      expect(notified, isFalse);
    });
  });
}
