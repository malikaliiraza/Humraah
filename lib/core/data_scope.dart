import '../features/auth/auth_service.dart';
import '../features/routes/data/models/bus_route.dart';

/// Data scoping: student/parent see only their own route and data.
/// Parent is linked to the child's student ID (their verified
/// identifier), so the same filter covers both. Office/teacher/driver
/// see operational lists; demo sees labelled sample data.
class DataScope {
  static bool get _scopedRoles => true;

  static bool isScoped(AuthService auth) {
    // Demo student/parent are scoped too, so owner checking shows the
    // real behaviour: only own route/bus/next stops.
    return _scopedRoles &&
        (auth.role == UserRole.student || auth.role == UserRole.parent);
  }

  /// Routes visible to this user. [ownRouteIds] come from their own
  /// ticket/pass allotment; verified student/parent with no allotment
  /// see none (honest empty state), never other students' routes data.
  static List<BusRoute> visibleRoutes(
    AuthService auth,
    List<BusRoute> routes,
    Set<String> ownRouteIds,
  ) {
    if (!isScoped(auth)) return routes;
    return routes.where((r) => ownRouteIds.contains(r.id)).toList();
  }

  /// Whether an alert/announcement for [routeId] is visible.
  static bool alertVisible(
    AuthService auth,
    String? routeId,
    Set<String> ownRouteIds,
  ) {
    if (!isScoped(auth)) return true;
    if (routeId == null) return true; // general announcement
    return ownRouteIds.contains(routeId);
  }
}
