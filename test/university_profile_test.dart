import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saferide_campus/features/branding/models/university_profile.dart';

void main() {
  group('defaults', () {
    test('default profile is Riphah International University, Sahiwal Campus',
        () {
      const profile = UniversityProfile.defaultProfile;
      expect(profile.name, 'Riphah International University');
      expect(profile.tagline, 'Sahiwal Campus');
      expect(profile.brandColorKey, 'teal');
      expect(profile.brandColor, const Color(0xFF0C4444));
    });
  });

  group('monogram', () {
    test('two-word name gives the first letters of the first two words', () {
      const profile = UniversityProfile(
        name: 'Riphah International University',
        tagline: 'Sahiwal Campus',
        brandColorKey: 'teal',
      );
      expect(profile.monogram, 'RI');
    });

    test('single-word name gives its first two letters', () {
      const profile = UniversityProfile(
        name: 'Riphah',
        tagline: '',
        brandColorKey: 'teal',
      );
      expect(profile.monogram, 'RI');
    });

    test('empty and blank names give SR', () {
      const empty = UniversityProfile(
        name: '',
        tagline: '',
        brandColorKey: 'teal',
      );
      expect(empty.monogram, 'H');
      const blank = UniversityProfile(
        name: '   ',
        tagline: '',
        brandColorKey: 'teal',
      );
      expect(blank.monogram, 'H');
    });

    test('lowercase input is uppercased', () {
      const profile = UniversityProfile(
        name: 'lahore university',
        tagline: '',
        brandColorKey: 'teal',
      );
      expect(profile.monogram, 'LU');
    });

    test('extra spaces between words are ignored', () {
      const profile = UniversityProfile(
        name: '  Punjab   University  ',
        tagline: '',
        brandColorKey: 'teal',
      );
      expect(profile.monogram, 'PU');
    });
  });

  group('brand colours', () {
    test('each preset key maps to its colour', () {
      expect(
        const UniversityProfile(
          name: 'X',
          tagline: '',
          brandColorKey: 'teal',
        ).brandColor,
        const Color(0xFF0C4444),
      );
      expect(
        const UniversityProfile(
          name: 'X',
          tagline: '',
          brandColorKey: 'navy',
        ).brandColor,
        const Color(0xFF1E3A5F),
      );
      expect(
        const UniversityProfile(
          name: 'X',
          tagline: '',
          brandColorKey: 'green',
        ).brandColor,
        const Color(0xFF166534),
      );
      expect(
        const UniversityProfile(
          name: 'X',
          tagline: '',
          brandColorKey: 'maroon',
        ).brandColor,
        const Color(0xFF7F1D1D),
      );
      expect(
        const UniversityProfile(
          name: 'X',
          tagline: '',
          brandColorKey: 'plum',
        ).brandColor,
        const Color(0xFF581C87),
      );
    });

    test('unknown key falls back to teal', () {
      const profile = UniversityProfile(
        name: 'X',
        tagline: '',
        brandColorKey: 'chartreuse',
      );
      expect(profile.brandColor, const Color(0xFF0C4444));
    });

    test('five presets are offered', () {
      expect(UniversityProfile.brandColors.length, 5);
      expect(
        UniversityProfile.brandColors.keys.toSet(),
        <String>{'teal', 'navy', 'green', 'maroon', 'plum'},
      );
    });
  });

  group('JSON', () {
    test('round-trip keeps every field', () {
      const profile = UniversityProfile(
        name: 'Lahore University',
        tagline: 'Main Campus',
        brandColorKey: 'navy',
      );
      final restored = UniversityProfile.fromJson(profile.toJson());
      expect(restored, profile);
      expect(restored.name, 'Lahore University');
      expect(restored.tagline, 'Main Campus');
      expect(restored.brandColorKey, 'navy');
    });

    test('fromJson with missing keys falls back to the defaults', () {
      final restored = UniversityProfile.fromJson(<String, dynamic>{});
      expect(restored, UniversityProfile.defaultProfile);
    });

    test('fromJson with an unknown colour key falls back to teal', () {
      final restored = UniversityProfile.fromJson(<String, dynamic>{
        'name': 'Lahore University',
        'tagline': 'Main Campus',
        'brandColorKey': 'chartreuse',
      });
      expect(restored.name, 'Lahore University');
      expect(restored.brandColorKey, 'teal');
    });

    test('fromJson with a blank name falls back to the default name', () {
      final restored = UniversityProfile.fromJson(<String, dynamic>{
        'name': '   ',
        'tagline': 'Main Campus',
        'brandColorKey': 'navy',
      });
      expect(restored.name, 'Riphah International University');
      expect(restored.tagline, 'Main Campus');
      expect(restored.brandColorKey, 'navy');
    });
  });

  group('validateName', () {
    test('accepts a normal name', () {
      expect(
        UniversityProfile.validateName('Lahore University'),
        isNull,
      );
    });

    test('rejects empty and blank names', () {
      expect(
        UniversityProfile.validateName(''),
        'Enter a university name',
      );
      expect(
        UniversityProfile.validateName('   '),
        'Enter a university name',
      );
    });

    test('rejects names over 80 characters', () {
      expect(
        UniversityProfile.validateName('A' * 81),
        'University name must be 80 characters or fewer',
      );
      expect(UniversityProfile.validateName('A' * 80), isNull);
    });

    test('leading and trailing spaces do not count', () {
      expect(
        UniversityProfile.validateName('  Lahore University  '),
        isNull,
      );
    });
  });

  group('equality', () {
    test('same fields are equal, different fields are not', () {
      const first = UniversityProfile(
        name: 'Lahore University',
        tagline: 'Main Campus',
        brandColorKey: 'navy',
      );
      const second = UniversityProfile(
        name: 'Lahore University',
        tagline: 'Main Campus',
        brandColorKey: 'navy',
      );
      expect(first, second);
      expect(first.hashCode, second.hashCode);
      expect(
        first.copyWith(tagline: 'City Campus'),
        isNot(first),
      );
      expect(first.copyWith(name: 'Lahore University'), first);
    });
  });
}
