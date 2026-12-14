import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../features/auth/auth_service.dart';
import 'app_localization.dart';
import 'page_container.dart';
import 'back_button.dart';

/// Which areas each role may open (v0.13.1 role gating).
///
/// Student and Parent use routes, live tracking, alerts, pass, fee,
/// ticket, announcements and SOS. Driver adds driver mode, ticket
/// scanning and live-location sharing. Transport Office adds the admin
/// dashboard and reports, plus scanning and sharing.
extension UserRoleAccess on UserRole {
  bool get canUseOfficeTools => this == UserRole.office;
  bool get canUseDriverTools =>
      this == UserRole.driver || this == UserRole.office;
  bool get canScanTickets => canUseDriverTools || this == UserRole.teacher;
  bool get isTeacher => this == UserRole.teacher;
  bool get canShareLiveBus => canUseDriverTools;
}

/// Guards a screen behind a role. When the selected role may not open
/// it, a clear state explains whose area it is, with a Back button.
/// Changing the role in More re-gates immediately because this watches
/// [AuthService].
///
/// When no [AuthService] is provided (single-screen widget tests that
/// pump a screen on its own), the screen is shown: the real app always
/// provides one, so gating always applies there.
class RoleGate extends StatelessWidget {
  const RoleGate({
    required this.allowed,
    required this.title,
    required this.child,
    super.key,
  });

  /// Whether [role] may open the guarded screen.
  final bool Function(UserRole role) allowed;

  /// App-bar title for the blocked state.
  final String title;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return roleGateBlock(context, allowed: allowed, title: title) ?? child;
  }
}

/// Returns the blocked state when the selected role may not open the
/// area, or null when it may. Screens call this at the top of build:
/// `final blocked = roleGateBlock(...); if (blocked != null) return blocked;`
Widget? roleGateBlock(
  BuildContext context, {
  required bool Function(UserRole role) allowed,
  required String title,
}) {
  AuthService? auth;
  try {
    auth = context.watch<AuthService>();
  } on ProviderNotFoundException {
    auth = null;
  }
  final role = auth?.role;
  if (auth == null || role == null || allowed(role)) return null;
  final l10n = AppLocalizations.of(context);
  return Scaffold(
    appBar: AppBar(
        leading: const HumrahBackButton(onDark: true),
        leadingWidth: 96,
        title: Text(title)),
    body: SingleChildScrollView(
      child: PageContainer(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.lock_outline, size: 40),
                const SizedBox(height: 16),
                Text(
                  allowed(UserRole.driver)
                      ? l10n.roleGateDriverTitle
                      : l10n.roleGateOfficeTitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(l10n.roleGateBody, textAlign: TextAlign.center),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back),
                  label: Text(l10n.back),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
