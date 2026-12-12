import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saferide_campus/features/announcements/data/announcement_repository.dart';
import 'package:saferide_campus/features/announcements/presentation/announcements_screen.dart';
import 'package:saferide_campus/features/routes/data/repositories/route_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> pumpFeed(
    WidgetTester tester,
    AnnouncementRepository repository,
  ) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<RouteRepository>.value(
            value: RouteRepository(),
          ),
          ChangeNotifierProvider<AnnouncementRepository>.value(
            value: repository,
          ),
        ],
        child: const MaterialApp(home: AnnouncementsScreen()),
      ),
    );
    await tester.pump();
  }

  testWidgets('empty state renders when the office has posted nothing',
      (tester) async {
    // A stored empty list means the first run already happened, so no
    // samples are seeded.
    SharedPreferences.setMockInitialValues(<String, Object>{
      AnnouncementRepository.announcementsKey: jsonEncode(<Object>[]),
    });
    final repository = AnnouncementRepository();
    await repository.load();
    await pumpFeed(tester, repository);

    expect(find.text('Announcements'), findsOneWidget);
    expect(
      find.text(
        'No announcements yet — the transport office posts delay alerts and notices here.',
      ),
      findsOneWidget,
    );
    expect(find.text('Mark all read'), findsNothing);
  });

  testWidgets('seeded samples render with their kind chips', (tester) async {
    final repository = AnnouncementRepository();
    await repository.load();
    await pumpFeed(tester, repository);

    expect(find.text('Delay alert'), findsOneWidget);
    expect(find.text('General notice'), findsOneWidget);
    expect(find.textContaining('(Sample)'), findsNWidgets(2));
    expect(find.text('Route A'), findsOneWidget);
    // Opening Announcements clears the unread dots and badge (v0.13.1).
    expect(repository.unreadCount, 0);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Icon &&
            widget.icon == Icons.circle &&
            widget.color != null,
      ),
      findsNothing,
    );
    expect(find.text('Mark all read'), findsNothing);
  });

  testWidgets('opening the feed clears the unread dots', (tester) async {
    final repository = AnnouncementRepository();
    await repository.load();
    expect(repository.unreadCount, 2);
    await pumpFeed(tester, repository);
    await tester.pump();

    expect(repository.unreadCount, 0);
    expect(find.text('Mark all read'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Icon && widget.icon == Icons.circle,
      ),
      findsNothing,
    );
  });

  testWidgets('tapping an announcement marks it read and expands the body',
      (tester) async {
    final repository = AnnouncementRepository();
    await repository.load();
    await pumpFeed(tester, repository);

    await tester.tap(find.textContaining('Route A delay updates'));
    await tester.pump();

    expect(repository.unreadCount, 0);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Icon && widget.icon == Icons.circle,
      ),
      findsNothing,
    );
  });

  testWidgets('deleting asks first, then removes the announcement',
      (tester) async {
    final repository = AnnouncementRepository();
    await repository.load();
    await pumpFeed(tester, repository);

    await tester.tap(find.byIcon(Icons.delete_outline).first);
    await tester.pump();
    expect(find.text('Delete this announcement?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pump();

    expect(repository.announcements.length, 1);
    expect(find.textContaining('(Sample)'), findsOneWidget);
  });

  testWidgets('keeping the announcement in the delete dialog removes nothing',
      (tester) async {
    final repository = AnnouncementRepository();
    await repository.load();
    await pumpFeed(tester, repository);

    await tester.tap(find.byIcon(Icons.delete_outline).first);
    await tester.pump();
    await tester.tap(find.text('Cancel'));
    await tester.pump();

    expect(repository.announcements.length, 2);
    expect(find.textContaining('(Sample)'), findsNWidgets(2));
  });
}
