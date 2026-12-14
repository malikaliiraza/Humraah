import 'package:flutter/material.dart';

/// Design tokens for Humrah (ہمراہ).
///
/// Direction (unslop pass, v0.12.1): punctual, plain-spoken, reassuring.
/// The world is the transport office notice board and the printed bus
/// pass: warm paper neutrals, one deep teal brand colour, and amber kept
/// only for what needs attention (delays, alerts). The chrome stays
/// quiet; the one bright element on a screen is the route status or the
/// bus pass itself. No gradients, no glow, no pill-shaped everything.
///
/// Urdu rules win over the Latin ones: letter spacing is zero everywhere
/// (tracking breaks joined Urdu letters), line heights are generous so
/// Nastaliq marks are not clipped, and the layout mirrors in Urdu (see
/// main.dart). Digits stay Western (0-9) in both languages, one system.
class AppTheme {
  AppTheme._();

  /// The one brand accent. Also the default university brand colour;
  /// the transport office can rebrand in-app (UniversityProfile).
  static const Color primaryTeal = Color(0xFF0C4444);
  static const Color primaryTealDark = Color(0xFF072E2E);

  /// Warm paper background, tinted toward the notice-board world.
  static const Color backgroundPearl = Color(0xFFE9E1CF);

  /// Semantic colours only: amber means pay attention, green means on
  /// time or valid, red means delayed, expired or emergency. They are
  /// never decoration.
  static const Color alertAmber = Color(0xFFB45309);

  /// Brighter amber, used only inside the ہمراہ logo wordmark and arc.
  static const Color amberBright = Color(0xFFD97706);
  static const Color onTimeGreen = Color(0xFF15803D);
  static const Color dangerRed = Color(0xFFB91C1C);

  // One warm neutral ramp. Surfaces, hairlines and the three text roles
  // all come from here; nothing else invents a tint.
  static const Color _card = Color(0xFFFFFFFF);
  static const Color _raised = Color(0xFFEFE9DF);
  static const Color _hairline = Color(0xFFC4B498);
  static const Color _ink = Color(0xFF211D17);
  static const Color _inkSecondary = Color(0xFF5E554A);
  static const Color inkMuted = Color(0xFF7B7266);

  /// Card corner. Controls nested inside a card use [controlRadius],
  /// so the inner corner is the outer corner minus the padding.
  static const double radius = 12;
  static const double controlRadius = 8;
  static const double tagRadius = 8;

  /// Page padding step; all spacing sits on the 4px grid.
  static const double spacing = 16;

  /// The SOS icon, forced left-to-right so the Latin letters never
  /// mirror in Urdu.
  static Widget sosIcon({double? size, Color? color}) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Icon(Icons.sos, size: size, color: color),
    );
  }

  /// The "go to this screen" chevron, mirrored in Urdu.
  static IconData forwardChevron(BuildContext context) =>
      Directionality.of(context) == TextDirection.rtl
          ? Icons.chevron_left
          : Icons.chevron_right;

  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: primaryTeal,
      onPrimary: Colors.white,
      secondary: alertAmber,
      onSecondary: Colors.white,
      error: dangerRed,
      onError: Colors.white,
      surface: _card,
      onSurface: _ink,
      onSurfaceVariant: _inkSecondary,
      surfaceContainerLowest: _card,
      surfaceContainerLow: backgroundPearl,
      surfaceContainer: _raised,
      surfaceContainerHigh: _raised,
      surfaceContainerHighest: _raised,
      outline: inkMuted,
      outlineVariant: _hairline,
    );

    // Weights stay 400-600; hierarchy comes from size and colour.
    // Letter spacing is zero on every style, including large text,
    // because the same styles render Urdu. Figures are tabular so
    // times, counts and pass numbers line up in a column.
    const tabular = <FontFeature>[FontFeature.tabularFigures()];
    const textTheme = TextTheme(
      headlineSmall: TextStyle(
        fontSize: 24,
        height: 1.35,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        color: _ink,
        fontFeatures: tabular,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        height: 1.4,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        color: _ink,
        fontFeatures: tabular,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        height: 1.45,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        color: _ink,
        fontFeatures: tabular,
      ),
      titleSmall: TextStyle(
        fontSize: 14,
        height: 1.45,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        color: _ink,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        height: 1.6,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: _ink,
        fontFeatures: tabular,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        height: 1.6,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: _ink,
        fontFeatures: tabular,
      ),
      bodySmall: TextStyle(
        fontSize: 13,
        height: 1.55,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: _inkSecondary,
        fontFeatures: tabular,
      ),
      labelLarge: TextStyle(
        fontSize: 15,
        height: 1.4,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        color: _ink,
      ),
      labelMedium: TextStyle(
        fontSize: 13,
        height: 1.45,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
        color: _inkSecondary,
      ),
      labelSmall: TextStyle(
        fontSize: 12,
        height: 1.45,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
        color: inkMuted,
      ),
    );

    final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(controlRadius),
    );
    const buttonText = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: backgroundPearl,
      textTheme: textTheme,
      // One icon size and one colour role in the chrome. Semantic
      // colours on an icon mean the icon itself is the status.
      iconTheme: const IconThemeData(size: 20, color: _inkSecondary),
      appBarTheme: const AppBarTheme(
        backgroundColor: primaryTeal,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 18,
          height: 1.4,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
          color: Colors.white,
        ),
        iconTheme: IconThemeData(size: 22, color: Colors.white),
      ),
      // Depth from a hairline, not a shadow.
      cardTheme: CardThemeData(
        color: _card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: const BorderSide(color: _hairline, width: 1.2),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: _hairline,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: _inkSecondary,
        textColor: _ink,
        titleTextStyle: TextStyle(
          fontSize: 15,
          height: 1.45,
          fontWeight: FontWeight.w500,
          letterSpacing: 0,
          color: _ink,
        ),
        subtitleTextStyle: TextStyle(
          fontSize: 13,
          height: 1.55,
          fontWeight: FontWeight.w400,
          letterSpacing: 0,
          color: _inkSecondary,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryTeal,
          foregroundColor: Colors.white,
          elevation: 0,
          textStyle: buttonText,
          shape: controlShape,
          minimumSize: const Size.fromHeight(48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryTeal,
          foregroundColor: Colors.white,
          textStyle: buttonText,
          shape: controlShape,
          minimumSize: const Size.fromHeight(48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryTeal,
          textStyle: buttonText,
          shape: controlShape,
          side: const BorderSide(color: inkMuted, width: 1.2),
          minimumSize: const Size.fromHeight(48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaryTeal,
          textStyle: buttonText,
          shape: controlShape,
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
      ),
      // Chips are quiet tags with a control corner, not glowing pills.
      chipTheme: ChipThemeData(
        backgroundColor: _raised,
        selectedColor: primaryTeal,
        labelStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          letterSpacing: 0,
          color: _ink,
        ),
        secondaryLabelStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          letterSpacing: 0,
          color: Colors.white,
        ),
        side: const BorderSide(color: _hairline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tagRadius),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          foregroundColor: _inkSecondary,
          selectedForegroundColor: Colors.white,
          selectedBackgroundColor: primaryTeal,
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 0,
          ),
          shape: controlShape,
          side: const BorderSide(color: _hairline),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _card,
        labelStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          letterSpacing: 0,
          color: _inkSecondary,
        ),
        hintStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          letterSpacing: 0,
          color: inkMuted,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: _hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: inkMuted, width: 1.1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: primaryTeal, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: dangerRed),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: dangerRed, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? Colors.white : inkMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? primaryTeal : _raised,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(_hairline),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: primaryTeal,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: _ink,
        contentTextStyle: const TextStyle(
          fontSize: 14,
          height: 1.5,
          fontWeight: FontWeight.w400,
          letterSpacing: 0,
          color: Colors.white,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(controlRadius),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: _card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: const BorderSide(color: _hairline),
        ),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: Colors.white,
        unselectedLabelColor: Color(0xCCFFFFFF),
        indicatorColor: amberBright,
        indicatorSize: TabBarIndicatorSize.tab,
        labelStyle: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
        unselectedLabelStyle: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          letterSpacing: 0,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: _card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
        ),
      ),
    );
  }
}
