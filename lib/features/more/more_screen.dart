import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_localization.dart';
import '../../core/app_theme.dart';
import '../../core/humrah_logo.dart';
import '../../core/install_app_button.dart';
import '../../core/page_container.dart';
import '../../core/role_gate.dart';
import '../admin/presentation/admin_dashboard_screen.dart';
import '../admin/presentation/admin_reports_screen.dart';
import '../announcements/presentation/announcements_screen.dart';
import '../attendance/presentation/driver_mode_screen.dart';
import '../auth/auth_service.dart';
import '../info/info_screens.dart';
import '../pass/presentation/digital_pass_screen.dart';
import '../sos/presentation/sos_screen.dart';
import '../tickets/presentation/qr_scan_screen.dart';
import '../tickets/presentation/trip_ticket_screen.dart';

/// More page: profile, role, language, every existing tool, and the
/// information pages.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  String _roleLabel(AppLocalizations l10n, UserRole? role) {
    return switch (role) {
      UserRole.student => l10n.roleStudent,
      UserRole.parent => l10n.roleParent,
      UserRole.driver => l10n.roleDriver,
      UserRole.teacher => l10n.roleTeacher,
      UserRole.office => l10n.roleOffice,
      null => l10n.roleStudent,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = context.watch<AuthService>();
    final languageService = context.watch<LanguageService>();
    final name = auth.displayName ?? auth.email ?? '';

    void push(Widget screen) => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));

    final role = auth.role ?? UserRole.student;
    // Role gating: students and parents do not see transport office,
    // driver mode or scanning. Changing the role above re-gates this
    // list immediately.
    final tools = <(IconData, String, VoidCallback)>[
      (Icons.badge, l10n.myBusPass, () => push(const DigitalPassScreen())),
      (
        Icons.confirmation_number_outlined,
        role == UserRole.office || role == UserRole.teacher
            ? l10n.tripTickets
            : l10n.myTicket,
        () => push(const TripTicketScreen())
      ),
      (
        Icons.campaign,
        l10n.openAnnouncements,
        () => push(const AnnouncementsScreen())
      ),
      if (role.canUseOfficeTools) ...[
        (
          Icons.admin_panel_settings,
          l10n.transportOffice,
          () => push(const AdminDashboardScreen())
        ),
        (Icons.bar_chart, l10n.reports, () => push(const AdminReportsScreen())),
      ],
      if (role.canUseDriverTools)
        (
          Icons.directions_bus,
          l10n.driverMode,
          () => push(const DriverModeScreen())
        ),
      if (role.canScanTickets)
        (
          Icons.qr_code_scanner,
          l10n.scanTicketConductor,
          () => push(const QrScanScreen())
        ),
      (Icons.sos, l10n.sosEmergency, () => push(const SosScreen())),
    ];
    final info = <(IconData, String, InfoKind)>[
      (Icons.info_outline, l10n.aboutHumrah, InfoKind.about),
      (Icons.shield_outlined, l10n.safetyPrivacy, InfoKind.safety),
      (Icons.help_outline, l10n.helpFaq, InfoKind.help),
      (Icons.support_agent, l10n.contactOffice, InfoKind.contact),
    ];

    return SingleChildScrollView(
      child: PageContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.moreTitle,
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: auth.photoUrl != null
                    ? CircleAvatar(
                        backgroundImage: NetworkImage(auth.photoUrl!))
                    : const CircleAvatar(
                        backgroundColor: AppTheme.primaryTeal,
                        child: Icon(Icons.person, color: Colors.white),
                      ),
                title: Text(name),
                subtitle: Text(
                    '${auth.email ?? ''}\n${l10n.yourRole}: ${_roleLabel(l10n, auth.role)}'),
                isThreeLine: true,
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.changeRole,
                        style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 8),
                    Text(l10n.verifiedRoleNote),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const Key('changeRoleButton'),
                            onPressed: () =>
                                context.read<AuthService>().enterAnotherCode(),
                            icon: const Icon(Icons.swap_horiz),
                            label: Text(l10n.changeRole),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                              backgroundColor: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            key: const Key('enterAnotherCodeButton'),
                            onPressed: () =>
                                context.read<AuthService>().enterAnotherCode(),
                            icon: const Icon(Icons.key_outlined),
                            label: Text(l10n.enterAnotherCode),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Text(l10n.languageLabel,
                              style: Theme.of(context).textTheme.titleSmall),
                        ),
                        SegmentedButton<AppLanguage>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                                value: AppLanguage.english,
                                label: Text('English')),
                            ButtonSegment(
                                value: AppLanguage.urdu, label: Text('اردو')),
                          ],
                          selected: {languageService.language},
                          onSelectionChanged: (s) =>
                              languageService.setLanguage(s.first),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SectionTitle(l10n.quickActions),
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < tools.length; i++) ...[
                    if (i > 0) const Divider(indent: 56),
                    ListTile(
                      leading: tools[i].$1 == Icons.sos
                          ? AppTheme.sosIcon()
                          : Icon(tools[i].$1),
                      title: Text(tools[i].$2),
                      trailing: Icon(AppTheme.forwardChevron(context)),
                      onTap: tools[i].$3,
                    ),
                  ],
                ],
              ),
            ),
            SectionTitle(l10n.aboutHumrah),
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < info.length; i++) ...[
                    if (i > 0) const Divider(indent: 56),
                    ListTile(
                      leading: Icon(info[i].$1),
                      title: Text(info[i].$2),
                      trailing: Icon(AppTheme.forwardChevron(context)),
                      onTap: () => push(InfoScreen(kind: info[i].$3)),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
            const InstallAppButton(),
            const SizedBox(height: 20),
            const Center(child: HumrahLogo(size: 96, showTagline: false)),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => context.read<AuthService>().signOut(),
              icon: const Icon(Icons.logout),
              label: Text(l10n.signOut),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(l10n.versionLabel,
                  style: Theme.of(context).textTheme.bodySmall),
            ),
          ],
        ),
      ),
    );
  }
}
