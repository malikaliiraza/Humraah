import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_localization.dart';
import '../../core/app_theme.dart';
import '../../core/humrah_logo.dart';
import '../../core/page_container.dart';
import 'auth_service.dart';

/// First page: the ہمراہ logo, Continue with Google (real Firebase
/// popup when the university account is connected), and guest mode for
/// the university demo. The setup notice appears only when Firebase
/// config is missing; guest mode always works.
class SignInScreen extends StatelessWidget {
  const SignInScreen({super.key});

  Future<void> _google(BuildContext context) async {
    final auth = context.read<AuthService>();
    final l10n = AppLocalizations.of(context);
    final ok = await auth.signInWithGoogle();
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.signInFailed)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = context.watch<AuthService>();
    final languageService = context.watch<LanguageService>();
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: PageContainer(
            maxWidth: 560,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: SegmentedButton<AppLanguage>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: AppLanguage.english,
                        label: Text('English'),
                      ),
                      ButtonSegment(
                        value: AppLanguage.urdu,
                        label: Text('اردو'),
                      ),
                    ],
                    selected: {languageService.language},
                    onSelectionChanged: (s) =>
                        languageService.setLanguage(s.first),
                  ),
                ),
                const SizedBox(height: 16),
                const Center(child: HumrahLogo(size: 168)),
                const SizedBox(height: 24),
                Text(
                  l10n.signInTitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.signInBody,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: auth.busy ? null : () => _google(context),
                  icon: const _GoogleMark(),
                  label: Text(l10n.continueWithGoogle),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: AppTheme.primaryTeal),
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: auth.busy
                      ? null
                      : () => context.read<AuthService>().continueAsGuest(),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: Text(l10n.continueAsGuest),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.guestDemoNote,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (!auth.googleAvailable) ...[
                  const SizedBox(height: 16),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: Text(
                        l10n.googleSetupNotice,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                Text(
                  l10n.versionLabel,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The Google "G" drawn as four coloured arcs, no image asset needed.
class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 20,
      height: 20,
      child: CustomPaint(painter: _GoogleMarkPainter()),
    );
  }
}

class _GoogleMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    const colors = [
      Color(0xFF4285F4),
      Color(0xFF34A853),
      Color(0xFFFBBC05),
      Color(0xFFEA4335),
    ];
    for (var i = 0; i < 4; i++) {
      final paint = Paint()
        ..color = colors[i]
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.18;
      canvas.drawArc(
          rect.deflate(size.width * 0.12), -0.4 + i * 1.57, 1.35, false, paint);
    }
    final bar = Paint()..color = const Color(0xFF4285F4);
    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.52, size.height * 0.44, size.width * 0.46,
          size.height * 0.16),
      bar,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Role selection after sign-in or guest entry.
class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final roles = <(UserRole, IconData, String, String)>[
      (UserRole.student, Icons.school, l10n.roleStudent, l10n.roleStudentBody),
      (
        UserRole.parent,
        Icons.family_restroom,
        l10n.roleParent,
        l10n.roleParentBody
      ),
      (
        UserRole.driver,
        Icons.directions_bus,
        l10n.roleDriver,
        l10n.roleDriverBody
      ),
      (
        UserRole.office,
        Icons.admin_panel_settings,
        l10n.roleOffice,
        l10n.roleOfficeBody
      ),
    ];
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: PageContainer(
            maxWidth: 640,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: HumrahLogo(size: 128, showTagline: false)),
                const SizedBox(height: 24),
                Text(
                  l10n.chooseRole,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.chooseRoleBody,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                for (final (role, icon, title, body) in roles) ...[
                  Card(
                    child: ListTile(
                      leading: Icon(icon),
                      title: Text(title),
                      subtitle: Text(body),
                      trailing: Icon(AppTheme.forwardChevron(context)),
                      onTap: () => context.read<AuthService>().chooseRole(role),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
