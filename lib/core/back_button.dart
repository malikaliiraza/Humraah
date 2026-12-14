import 'package:flutter/material.dart';

import 'app_localization.dart';
import 'app_theme.dart';

/// Clear, visible Back control for every sub-screen (v0.14.1).
///
/// Pops the current route when there is one. When the screen is the
/// root of its stack (auth-stage screens swap the whole Navigator),
/// [onBack] runs instead, so Back still goes somewhere sensible
/// rather than doing nothing. With neither, it renders nothing, so
/// tab-root screens inside the shell do not show a dead button.
class HumrahBackButton extends StatelessWidget {
  const HumrahBackButton(
      {super.key, this.onBack, this.onDark = false, this.preferOnBack = false});

  final VoidCallback? onBack;

  /// True when placed on the deep-teal AppBar.
  final bool onDark;

  /// Run [onBack] even when a route could pop (wizard steps).
  final bool preferOnBack;

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    if (!canPop && onBack == null) return const SizedBox.shrink();
    final color = onDark ? Colors.white : AppTheme.primaryTeal;
    return TextButton.icon(
      key: const Key('humrahBackButton'),
      onPressed: () {
        if (preferOnBack && onBack != null) {
          onBack!.call();
        } else if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        } else {
          onBack?.call();
        }
      },
      style: TextButton.styleFrom(
        foregroundColor: color,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
      icon: Icon(
        Directionality.of(context) == TextDirection.rtl
            ? Icons.arrow_forward
            : Icons.arrow_back,
        size: 20,
        color: color,
      ),
      label: Text(AppLocalizations.of(context).backLabel),
    );
  }
}
