import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saferide_campus/features/map/live_map_screen.dart';

/// Widget tests for the live map screen.
///
/// Only the empty state is tested here: with location services mocked
/// off, the screen must show the honest "Location unavailable" state
/// instead of a map. Pumping FlutterMap with a fake position would need
/// tile-network access, so that path is deliberately not faked — the
/// map itself is verified by running the app on a device, not by this
/// test.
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

  testWidgets('no GPS shows the empty state, not a map', (tester) async {
    await settleMap(tester);

    expect(
      find.text(
        'Location unavailable — turn on location to see your bus on the map',
      ),
      findsOneWidget,
    );
    expect(find.text('Try again'), findsOneWidget);
    expect(
      find.text(
        'This map shows this phone GPS. Buses appear when their driver '
        'shares live location for the route.',
      ),
      findsOneWidget,
    );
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
