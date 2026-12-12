import '../../../../core/app_localization.dart';

/// One way a [BusRoute] definition can be invalid.
///
/// Returned by [BusRoute.validate] so the form can show a localized
/// message per field while the rules themselves stay pure Dart and
/// unit-testable without any widget or localization.
enum BusRouteValidationError {
  nameEmpty,
  nameTooLong,
  fromEmpty,
  fromTooLong,
  toEmpty,
  toTooLong,
  departureOutOfRange,
}

/// A campus bus route.
///
/// Times are minutes after midnight, local time. [observedDelaysMinutes]
/// holds the most recent observed delays for this route, newest last, and
/// the delay predictor reads them.
///
/// Since v0.12.0 the transport office can define its own routes
/// ([isCustom] true) from the admin dashboard; they are saved on this
/// device only. The three bundled sample routes ([isCustom] false) stay
/// clearly labelled as samples and cannot be edited or deleted. A custom
/// route starts with no observed delays, so its prediction is honestly
/// "on time, no history yet" until trips on it are recorded on the
/// device; its delays are never persisted with the route definition,
/// they come from the recorded trips.
class BusRoute {
  const BusRoute({
    required this.id,
    required this.name,
    required this.from,
    required this.to,
    required this.departureMinutes,
    this.isCustom = false,
    this.observedDelaysMinutes = const <int>[],
  });

  final String id;
  final String name;
  final String from;
  final String to;

  /// Scheduled departure, minutes after midnight (e.g. 7:30 AM = 450).
  /// Valid range is 0 to 1439 (see [validate]).
  final int departureMinutes;

  /// True when the transport office defined this route itself in the
  /// app. False for the bundled sample routes, which are read-only.
  final bool isCustom;

  /// Recent observed delays in minutes, newest last. Empty = no history
  /// yet, which is how every new custom route starts.
  final List<int> observedDelaysMinutes;

  /// Longest route name the office can enter, e.g. "Route D, City Loop".
  static const int maxNameLength = 60;

  /// Longest start or end place the office can enter.
  static const int maxPlaceLength = 80;

  /// Checks a route definition and returns every problem found, in
  /// field order. An empty list means the definition is valid.
  ///
  /// Names and places must be non-empty after trimming and within the
  /// length limits above; [departureMinutes] must be a time of day,
  /// 0 (midnight) to 1439 (11:59 PM).
  static List<BusRouteValidationError> validate({
    required String name,
    required String from,
    required String to,
    required int departureMinutes,
  }) {
    final errors = <BusRouteValidationError>[];
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      errors.add(BusRouteValidationError.nameEmpty);
    } else if (cleanName.length > maxNameLength) {
      errors.add(BusRouteValidationError.nameTooLong);
    }
    final cleanFrom = from.trim();
    if (cleanFrom.isEmpty) {
      errors.add(BusRouteValidationError.fromEmpty);
    } else if (cleanFrom.length > maxPlaceLength) {
      errors.add(BusRouteValidationError.fromTooLong);
    }
    final cleanTo = to.trim();
    if (cleanTo.isEmpty) {
      errors.add(BusRouteValidationError.toEmpty);
    } else if (cleanTo.length > maxPlaceLength) {
      errors.add(BusRouteValidationError.toTooLong);
    }
    if (departureMinutes < 0 || departureMinutes > 1439) {
      errors.add(BusRouteValidationError.departureOutOfRange);
    }
    return errors;
  }

  /// True when this route's own definition passes [validate].
  bool get isValidDefinition {
    return validate(
      name: name,
      from: from,
      to: to,
      departureMinutes: departureMinutes,
    ).isEmpty;
  }

  /// "7:30 AM" style label for [departureMinutes]; in Urdu the period
  /// comes first, "صبح 7:30", the natural Urdu order.
  String get departureLabel {
    final hour24 = departureMinutes ~/ 60;
    final minute = departureMinutes % 60;
    final l10n = AppLocalizations.current;
    final period = hour24 >= 12 ? l10n.pm : l10n.am;
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final time = '$hour12:${minute.toString().padLeft(2, '0')}';
    return l10n.language == AppLanguage.urdu
        ? '$period $time'
        : '$time $period';
  }

  BusRoute copyWith({
    String? name,
    String? from,
    String? to,
    int? departureMinutes,
    bool? isCustom,
    List<int>? observedDelaysMinutes,
  }) {
    return BusRoute(
      id: id,
      name: name ?? this.name,
      from: from ?? this.from,
      to: to ?? this.to,
      departureMinutes: departureMinutes ?? this.departureMinutes,
      isCustom: isCustom ?? this.isCustom,
      observedDelaysMinutes:
          observedDelaysMinutes ?? this.observedDelaysMinutes,
    );
  }

  /// The stored form of a custom route. [observedDelaysMinutes] is not
  /// persisted: a custom route's delays come from the trips recorded on
  /// this device, so they are rebuilt from that history on every launch
  /// instead of being frozen into the route definition.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'from': from,
      'to': to,
      'departureMinutes': departureMinutes,
      'isCustom': isCustom,
    };
  }

  /// Throws on a missing, malformed or invalid field, so the repository
  /// can skip a corrupt stored entry instead of crashing. A stored
  /// entry without [isCustom] (older data) loads as a sample route.
  factory BusRoute.fromJson(Map<String, dynamic> json) {
    final route = BusRoute(
      id: json['id'] as String,
      name: json['name'] as String,
      from: json['from'] as String,
      to: json['to'] as String,
      departureMinutes: json['departureMinutes'] as int,
      isCustom: json['isCustom'] as bool? ?? false,
    );
    if (route.id.trim().isEmpty || !route.isValidDefinition) {
      throw const FormatException('Invalid stored bus route.');
    }
    return route;
  }
}
