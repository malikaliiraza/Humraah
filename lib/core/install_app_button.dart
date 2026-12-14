import 'package:flutter/material.dart';

import 'app_localization.dart';
import 'app_theme.dart';
import 'install_prompt.dart' as install_prompt;

/// "Install app" button for the PWA.
///
/// Shown on the sign-in screen and in More. Tapping it triggers the
/// browser's own install prompt when Chrome has offered one
/// (`beforeinstallprompt`, captured in web/index.html). When no
/// prompt is available — iPhone Safari never fires one, and Chrome
/// may not have offered it yet — it opens clear step-by-step
/// instructions instead. Hidden completely once the app is running
/// installed (standalone display mode).
class InstallAppButton extends StatefulWidget {
  const InstallAppButton({
    super.key,
    this.installedOverride,
    this.promptAvailableOverride,
    this.promptOverride,
  });

  /// Test hooks; null means "ask the browser".
  final bool? installedOverride;
  final bool? promptAvailableOverride;
  final Future<bool> Function()? promptOverride;

  @override
  State<InstallAppButton> createState() => _InstallAppButtonState();
}

class _InstallAppButtonState extends State<InstallAppButton> {
  bool _installed = false;

  bool get _isInstalled =>
      _installed ||
      (widget.installedOverride ?? install_prompt.isRunningInstalled());

  Future<void> _onTap() async {
    final available = widget.promptAvailableOverride ??
        install_prompt.installPromptAvailable();
    if (available) {
      final prompt = widget.promptOverride ?? install_prompt.promptInstall;
      final accepted = await prompt();
      if (accepted && mounted) setState(() => _installed = true);
      return;
    }
    if (!mounted) return;
    await showInstallInstructions(context);
  }

  @override
  Widget build(BuildContext context) {
    if (_isInstalled) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return OutlinedButton.icon(
      key: const Key('installAppButton'),
      onPressed: _onTap,
      icon: const Icon(Icons.install_mobile_outlined),
      label: Text(l10n.installApp),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primaryTealDark,
        side: const BorderSide(color: AppTheme.primaryTeal, width: 1.6),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Step-by-step install instructions for browsers that do not offer
/// an install prompt (iPhone Safari, or Chrome before it offers one).
Future<void> showInstallInstructions(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const Key('installInstructionsDialog'),
      title: Row(
        children: [
          const Icon(Icons.install_mobile_outlined,
              color: AppTheme.primaryTeal),
          const SizedBox(width: 10),
          Expanded(child: Text(l10n.installAppTitle)),
          IconButton(
            key: const Key('installInstructionsCloseIcon'),
            tooltip: l10n.close,
            onPressed: () => Navigator.of(dialogContext).pop(),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.installAppBody),
            const SizedBox(height: 16),
            _InstallSteps(
              icon: Icons.android_outlined,
              title: l10n.installChromeTitle,
              body: l10n.installChromeBody,
            ),
            const SizedBox(height: 16),
            _InstallSteps(
              icon: Icons.phone_iphone_outlined,
              title: l10n.installIphoneTitle,
              body: l10n.installIphoneBody,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('installInstructionsCloseButton'),
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(l10n.close),
        ),
      ],
    ),
  );
}

class _InstallSteps extends StatelessWidget {
  const _InstallSteps({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppTheme.primaryTeal, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(body),
            ],
          ),
        ),
      ],
    );
  }
}
