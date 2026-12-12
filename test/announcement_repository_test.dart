import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:saferide_campus/features/announcements/data/announcement_repository.dart';
import 'package:saferide_campus/features/announcements/models/announcement.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('first run seeds exactly two labelled sample announcements', () async {
    final repository = AnnouncementRepository();
    await repository.load();

    expect(repository.announcements.length, 2);
    expect(repository.unreadCount, 2);
    for (final item in repository.announcements) {
      expect(item.title, contains('(Sample)'));
    }
    final kinds = repository.announcements.map((item) => item.kind).toSet();
    expect(kinds, <AnnouncementKind>{
      AnnouncementKind.delay,
      AnnouncementKind.general,
    });
    final delay = repository.announcements
        .firstWhere((item) => item.kind == AnnouncementKind.delay);
    expect(delay.routeId, 'route-a');
    expect(delay.routeName, 'Route A');
  });

  test('seeding happens once — a second load does not re-seed', () async {
    final repository = AnnouncementRepository();
    await repository.load();
    final first = repository.announcements.first;
    await repository.removeAnnouncement(first.id);

    final reloaded = AnnouncementRepository();
    await reloaded.load();
    expect(reloaded.announcements.length, 1);
    expect(
      reloaded.announcements.map((item) => item.id),
      isNot(contains(first.id)),
    );
  });

  test('posting adds an unread announcement, newest first', () async {
    final repository = AnnouncementRepository();
    await repository.load();
    final posted = await repository.postAnnouncement(
      title: '  Route B on time today  ',
      body: '  The Route B bus left on schedule.  ',
      kind: AnnouncementKind.general,
      routeId: 'route-b',
      routeName: 'Route B',
    );

    expect(posted.id, matches(RegExp(r'^ANN-\d{6}$')));
    expect(posted.title, 'Route B on time today');
    expect(posted.body, 'The Route B bus left on schedule.');
    expect(posted.routeId, 'route-b');
    expect(repository.announcements.first.id, posted.id);
    expect(repository.unreadCount, 3);
    expect(repository.isRead(posted.id), isFalse);

    final reloaded = AnnouncementRepository();
    await reloaded.load();
    expect(reloaded.announcements.first.id, posted.id);
    expect(reloaded.unreadCount, 3);
  });

  test('posting with a blank title or body throws and stores nothing',
      () async {
    final repository = AnnouncementRepository();
    await repository.load();

    expect(
      () => repository.postAnnouncement(
        title: '   ',
        body: 'A body with no title.',
        kind: AnnouncementKind.general,
      ),
      throwsArgumentError,
    );
    expect(
      () => repository.postAnnouncement(
        title: 'A title with no body.',
        body: '',
        kind: AnnouncementKind.delay,
      ),
      throwsArgumentError,
    );
    expect(repository.announcements.length, 2);
  });

  test('markRead clears one unread, markAllRead clears the rest', () async {
    final repository = AnnouncementRepository();
    await repository.load();
    final first = repository.announcements.first;
    final second = repository.announcements.last;

    await repository.markRead(first.id);
    expect(repository.isRead(first.id), isTrue);
    expect(repository.isRead(second.id), isFalse);
    expect(repository.unreadCount, 1);
    expect(
      repository.unreadAnnouncements.map((item) => item.id),
      <String>[second.id],
    );

    // Marking again is a no-op, not a crash.
    await repository.markRead(first.id);
    expect(repository.unreadCount, 1);

    await repository.markAllRead();
    expect(repository.unreadCount, 0);
    expect(repository.unreadAnnouncements, isEmpty);

    // Read state survives a reload.
    final reloaded = AnnouncementRepository();
    await reloaded.load();
    expect(reloaded.unreadCount, 0);
  });

  test('marking an unknown id read is a no-op', () async {
    final repository = AnnouncementRepository();
    await repository.load();

    await repository.markRead('ANN-999999');
    expect(repository.unreadCount, 2);
  });

  test('removing an announcement drops it and its read state', () async {
    final repository = AnnouncementRepository();
    await repository.load();
    final first = repository.announcements.first;
    await repository.markRead(first.id);

    await repository.removeAnnouncement(first.id);
    expect(repository.announcements.length, 1);
    expect(repository.unreadCount, 1);

    // Removing again is a no-op, not a crash.
    await repository.removeAnnouncement(first.id);
    expect(repository.announcements.length, 1);

    final reloaded = AnnouncementRepository();
    await reloaded.load();
    expect(reloaded.announcements.length, 1);
  });

  test('corrupt stored JSON loads as empty, and a bad entry is skipped',
      () async {
    final good = Announcement(
      id: 'ANN-483920',
      title: 'Kept announcement',
      body: 'This one is fine.',
      kind: AnnouncementKind.urgent,
      postedAt: DateTime(2026, 12, 8, 7, 42),
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      AnnouncementRepository.announcementsKey: jsonEncode(<Object>[
        good.toJson(),
        'not-an-announcement',
        <String, Object>{'id': 'missing-fields'},
        <String, Object>{
          'id': 'ANN-483921',
          'title': 'Bad kind',
          'body': 'This kind does not exist.',
          'kind': 'not-a-kind',
          'postedAt': DateTime(2026, 12, 8, 7, 43).toIso8601String(),
        },
      ]),
    });
    final repository = AnnouncementRepository();
    await repository.load();
    expect(repository.announcements.length, 1);
    expect(repository.announcements.first.title, 'Kept announcement');
    expect(repository.unreadCount, 1);

    SharedPreferences.setMockInitialValues(<String, Object>{
      AnnouncementRepository.announcementsKey: 'not-json',
    });
    final broken = AnnouncementRepository();
    await broken.load();
    expect(broken.announcements, isEmpty);
  });

  test('nextId looks like ANN- plus six digits', () {
    final repository = AnnouncementRepository();
    expect(repository.nextId(), matches(RegExp(r'^ANN-\d{6}$')));
  });
}
