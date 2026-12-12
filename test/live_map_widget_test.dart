import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:saferide_campus/features/map/live_map_screen.dart';

/// Widget tests for the live map screen.
///
/// With location services mocked off, the screen must still show the
/// map (centred on Sahiwal) with the honest "Location unavailable"
/// permission card, stats as "—", and the live buses list (v0.13.1).
/// No fake position is used.
///
/// The geolocator method channel is mocked because, with no handler, a
/// platform call never completes in tests (the test messenger forwards
/// it to the engine delegate, which has no platform to answer) — the
/// screen would sit on its loading spinner forever. Mocking the
/// platform to say "location services off" is the honest stand-in for
/// a phone with location off.
///
/// Note: the tests use explicit pumps, not pumpAndSettle — the loading
/// spinner animates continuously, so pumpAndSettle would never settle.
void main() {
  const channel = MethodChannel('flutter.baseflow.com/geolocator');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'isLocationServiceEnabled') {
        return false; // Location services off.
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Future<void> settleMap(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: LiveMapScreen()),
    );
    // Let the permission check finish and the empty state build.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
  }

  testWidgets('no GPS still shows the map with the permission card',
      (tester) async {
    await settleMap(tester);

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(
      find.text(
        'Location unavailable — turn on location to see your bus on the map',
      ),
      findsOneWidget,
    );
    expect(find.text('Try again'), findsOneWidget);
    // Stats are honest dashes until a fix, share is disabled, and the
    // live buses section is present regardless of permission.
    expect(find.text('—'), findsWidgets);
    final share = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text('Share my location'),
        matching: find.byType(OutlinedButton),
      ),
    );
    expect(share.onPressed, isNull);
    expect(find.text('Live buses'), findsOneWidget);
  });

  testWidgets('Try again does not crash when GPS is still unavailable',
      (tester) async {
    await settleMap(tester);

    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(
      find.text(
        'Location unavailable — turn on location to see your bus on the map',
      ),
      findsOneWidget,
    );
  });
}
