import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:saferide_campus/features/map/map_view_model.dart';

void main() {
  const sahiwal = LatLng(30.6682, 73.1116);
  const lahore = LatLng(31.5204, 74.3587);
  const okara = LatLng(30.8081, 73.4457);

  group('MapViewModel empty state', () {
    test('no position before the first fix', () {
      final model = MapViewModel();
      expect(model.hasPosition, isFalse);
      expect(model.currentPosition, isNull);
      expect(model.centre, isNull);
      expect(model.pathPoints, isEmpty);
    });

    test('follow-me starts on', () {
      expect(MapViewModel().followMe, isTrue);
    });
  });

  group('MapViewModel fixes', () {
    test('first fix sets the position and starts the trail', () {
      final model = MapViewModel();
      model.applyFix(sahiwal);

      expect(model.hasPosition, isTrue);
      expect(model.currentPosition, sahiwal);
      expect(model.centre, sahiwal);
      expect(model.pathPoints, <LatLng>[sahiwal]);
    });

    test('later fixes extend the trail in order', () {
      final model = MapViewModel();
      model.applyFix(sahiwal);
      model.applyFix(lahore);
      model.applyFix(okara);

      expect(model.currentPosition, okara);
      expect(model.centre, okara);
      expect(model.pathPoints, <LatLng>[sahiwal, lahore, okara]);
    });

    test('a repeated fix does not add a second trail point', () {
      final model = MapViewModel();
      model.applyFix(sahiwal);
      model.applyFix(sahiwal);

      expect(model.currentPosition, sahiwal);
      expect(model.pathPoints, <LatLng>[sahiwal]);
    });
  });

  group('MapViewModel follow-me', () {
    test('toggle switches follow-me off and back on', () {
      final model = MapViewModel();
      model.toggleFollowMe();
      expect(model.followMe, isFalse);
      model.toggleFollowMe();
      expect(model.followMe, isTrue);
    });

    test('setFollowMe sets the value', () {
      final model = MapViewModel();
      model.setFollowMe(false);
      expect(model.followMe, isFalse);
      model.setFollowMe(true);
      expect(model.followMe, isTrue);
    });
  });

  group('MapViewModel trail', () {
    test('clearTrail empties the path but keeps the position', () {
      final model = MapViewModel();
      model.applyFix(sahiwal);
      model.applyFix(lahore);
      model.clearTrail();

      expect(model.pathPoints, isEmpty);
      expect(model.hasPosition, isTrue);
      expect(model.currentPosition, lahore);
    });

    test('pathPoints is a copy — mutating it does not change the trail', () {
      final model = MapViewModel();
      model.applyFix(sahiwal);
      final points = model.pathPoints;
      expect(() => points.add(lahore), throwsUnsupportedError);
      expect(model.pathPoints, <LatLng>[sahiwal]);
    });
  });
}
