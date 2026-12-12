import 'package:flutter/material.dart';

import '../../../core/app_localization.dart';

/// The university this Humrah install belongs to.
///
/// The transport office sets its own name, tagline and brand colour in
/// the app, so the same build can be sold to any university instead of
/// being hard-coded to one. The profile is stored on the device by
/// [UniversityProfileRepository] and shown on the home screen, the admin
/// dashboard, the digital bus pass and the report CSVs.
class UniversityProfile {
  const UniversityProfile({
    required this.name,
    required this.tagline,
    required this.brandColorKey,
  });

  /// The profile the app ships with: Riphah International University,
  /// Sahiwal Campus.
  static const UniversityProfile defaultProfile = UniversityProfile(
    name: 'Riphah International University',
    tagline: 'Sahiwal Campus',
    brandColorKey: 'teal',
  );

  /// The five brand colours the office can pick from, keyed by the
  /// [brandColorKey] stored in the profile. Teal is the app's own deep
  /// teal, and the fallback for unknown keys. Display names live in
  /// [AppLocalizations.brandColorName] so the chips speak the app's
  /// current language.
  static const Map<String, Color> brandColors = <String, Color>{
    'teal': Color(0xFF0C4444),
    'navy': Color(0xFF1E3A5F),
    'green': Color(0xFF166534),
    'maroon': Color(0xFF7F1D1D),
    'plum': Color(0xFF581C87),
  };

  /// The university's name, e.g. "Riphah International University".
  final String name;

  /// The campus or tagline shown under the name, e.g. "Sahiwal Campus".
  final String tagline;

  /// Key into [brandColors]; unknown keys fall back to teal.
  final String brandColorKey;

  /// The brand colour for [brandColorKey], or teal for an unknown key.
  Color get brandColor {
    return brandColors[brandColorKey] ?? brandColors['teal']!;
  }

  /// Uppercase initials of the first two words of the name, for the
  /// monogram avatar: "Riphah International University" → "RI". A
  /// single-word name gives its first two letters; a blank name gives
  /// "H" (Humrah).
  String get monogram {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList(growable: false);
    if (words.isEmpty) return 'H';
    if (words.length == 1) {
      final word = words.first;
      return word.length == 1
          ? word.toUpperCase()
          : word.substring(0, 2).toUpperCase();
    }
    return (words[0][0] + words[1][0]).toUpperCase();
  }

  UniversityProfile copyWith({
    String? name,
    String? tagline,
    String? brandColorKey,
  }) {
    return UniversityProfile(
      name: name ?? this.name,
      tagline: tagline ?? this.tagline,
      brandColorKey: brandColorKey ?? this.brandColorKey,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'name': name,
      'tagline': tagline,
      'brandColorKey': brandColorKey,
    };
  }

  /// Tolerates stored profiles missing fields or carrying an unknown
  /// colour key: each bad field falls back to the default profile's
  /// value instead of crashing.
  factory UniversityProfile.fromJson(Map<String, dynamic> json) {
    final name = json['name'];
    final tagline = json['tagline'];
    final brandColorKey = json['brandColorKey'];
    return UniversityProfile(
      name:
          name is String && name.trim().isNotEmpty ? name : defaultProfile.name,
      tagline: tagline is String ? tagline : defaultProfile.tagline,
      brandColorKey:
          brandColorKey is String && brandColors.containsKey(brandColorKey)
              ? brandColorKey
              : defaultProfile.brandColorKey,
    );
  }

  /// An error message for an invalid university name, or null when the
  /// name is fine: trimmed, non-empty, at most 80 characters. The message
  /// is in the app's current language.
  static String? validateName(String value) {
    final trimmed = value.trim();
    final l10n = AppLocalizations.current;
    if (trimmed.isEmpty) return l10n.enterUniversityName;
    if (trimmed.length > 80) {
      return l10n.universityNameTooLong;
    }
    return null;
  }

  @override
  bool operator ==(Object other) {
    return other is UniversityProfile &&
        other.name == name &&
        other.tagline == tagline &&
        other.brandColorKey == brandColorKey;
  }

  @override
  int get hashCode => Object.hash(name, tagline, brandColorKey);
}
