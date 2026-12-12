import 'package:flutter/material.dart';

import 'app_localization.dart';
import 'app_theme.dart';

/// The ہمراہ logo, in the style the user asked for (like the Dastak
/// mark): the Urdu word ہمراہ large on top, the stylised English
/// wordmark "Humrah" below it (H in teal, the rest in amber), a small
/// tagline under that, all inside a teal-ringed circle with an amber
/// route arc at the bottom.
///
/// The Urdu word is set in the bundled Noto Nastaliq Urdu so it renders
/// correctly on every device and in both app languages. Letter spacing
/// is zero, as Urdu rules require.
class HumrahLogo extends StatelessWidget {
  const HumrahLogo({this.size = 160, this.showTagline = true, super.key});

  final double size;
  final bool showTagline;

  static const String urduName = 'ہمراہ';
  static const String englishName = 'Humrah';
  static const String nastaliqFamily = 'NotoNastaliqUrdu';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final urdu = l10n.language == AppLanguage.urdu;
    return Semantics(
      label: 'ہمراہ Humrah',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: const Color(0xFFFDFBF7),
          shape: BoxShape.circle,
          border: Border.all(color: AppTheme.primaryTeal, width: size * 0.022),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Amber route arc along the bottom of the circle.
            Positioned.fill(
              child: CustomPaint(painter: _RouteArcPainter()),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: size * 0.08),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Nastaliq is tall; give it room and never clip marks.
                  SizedBox(
                    height: size * 0.34,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        urduName,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: nastaliqFamily,
                          fontSize: size * 0.30,
                          height: 1.6,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0,
                          color: AppTheme.primaryTeal,
                        ),
                      ),
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: RichText(
                      textDirection: TextDirection.ltr,
                      text: TextSpan(
                        style: TextStyle(
                          fontSize: size * 0.145,
                          height: 1.1,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0,
                        ),
                        children: const [
                          TextSpan(
                            text: 'H',
                            style: TextStyle(color: AppTheme.primaryTeal),
                          ),
                          TextSpan(
                            text: 'umrah',
                            style: TextStyle(color: AppTheme.amberBright),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (showTagline) ...[
                    SizedBox(height: size * 0.02),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        urdu ? l10n.taglineUrdu : l10n.tagline,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: urdu ? nastaliqFamily : null,
                          fontSize: size * 0.052,
                          height: urdu ? 1.7 : 1.3,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0,
                          color: AppTheme.inkMuted,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small horizontal lockup for app bars: mini circle with ہمراہ plus
/// the English wordmark beside it.
class HumrahWordmark extends StatelessWidget {
  const HumrahWordmark({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: const Color(0xFFFDFBF7),
            shape: BoxShape.circle,
            border: Border.all(color: AppTheme.amberBright, width: 1.5),
          ),
          alignment: Alignment.center,
          child: const Text(
            HumrahLogo.urduName,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: HumrahLogo.nastaliqFamily,
              fontSize: 13,
              height: 1.6,
              fontWeight: FontWeight.w700,
              letterSpacing: 0,
              color: AppTheme.primaryTeal,
            ),
          ),
        ),
        const SizedBox(width: 8),
        const Text(
          'Humrah',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            letterSpacing: 0,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}

class _RouteArcPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppTheme.amberBright
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.022
      ..strokeCap = StrokeCap.round;
    final rect = Offset.zero & size;
    // Bottom arc, matching the amber segment in the generated icons.
    canvas.drawArc(rect.deflate(size.width * 0.011), 0.6, 1.94, false, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
