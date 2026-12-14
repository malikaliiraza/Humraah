import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_localization.dart';
import '../../../core/app_theme.dart';
import '../../../core/role_gate.dart';
import '../../../core/page_container.dart';
import '../../announcements/models/announcement.dart';
import '../../announcements/presentation/post_announcement_sheet.dart';
import '../../branding/data/university_profile_repository.dart';
import '../../branding/presentation/university_branding_screen.dart';
import '../../routes/data/models/bus_route.dart';
import '../../auth/invites_screen.dart';
import '../../routes/data/repositories/route_repository.dart';
import '../data/admin_repository.dart';
import '../models/admin_bus.dart';
import '../models/admin_driver.dart';
import '../models/admin_student.dart';
import 'admin_entry_sheet.dart';
import 'admin_reports_screen.dart';
import 'route_entry_sheet.dart';
import '../../../core/back_button.dart';

/// Admin dashboard for the transport office: the buses, drivers and
/// students the office has added, plus the routes.
///
/// The megaphone action in the app bar posts an announcement to the
/// students' feed. All records live on this device only, and there is
/// no account or backend.
/// The lists start empty; the office adds its own records with the Add
/// button. Since v0.12.0 the office can also add its own routes in the
/// Routes section, edit them and delete them; the bundled sample routes
/// are marked Sample and stay read-only.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key, this.showVerificationCodes = false});

  /// Admin opens straight at Verification codes when requested.
  final bool showVerificationCodes;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    if (widget.showVerificationCodes) {
      // Admin opens straight at Verification codes when requested.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const InvitesScreen()));
        }
      });
    }
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) return;
      if (_tabIndex != _tabController.index) {
        setState(() => _tabIndex = _tabController.index);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  AdminEntryKind get _currentKind {
    return AdminEntryKind.values[_tabIndex];
  }

  Future<void> _addEntry() async {
    final result = await showModalBottomSheet<Object?>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AdminEntrySheet(kind: _currentKind),
    );
    if (result == null || !mounted) return;
    final admin = context.read<AdminRepository>();
    switch (_currentKind) {
      case AdminEntryKind.bus:
        await admin.addBus(result as AdminBus);
      case AdminEntryKind.driver:
        await admin.addDriver(result as AdminDriver);
      case AdminEntryKind.student:
        await admin.addStudent(result as AdminStudent);
    }
  }

  Future<void> _editBus(AdminBus bus) async {
    final result = await showModalBottomSheet<Object?>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          AdminEntrySheet(kind: AdminEntryKind.bus, existingBus: bus),
    );
    if (result == null || !mounted) return;
    await context.read<AdminRepository>().updateBus(result as AdminBus);
  }

  Future<void> _editDriver(AdminDriver driver) async {
    final result = await showModalBottomSheet<Object?>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AdminEntrySheet(
        kind: AdminEntryKind.driver,
        existingDriver: driver,
      ),
    );
    if (result == null || !mounted) return;
    await context.read<AdminRepository>().updateDriver(result as AdminDriver);
  }

  Future<void> _editStudent(AdminStudent student) async {
    final result = await showModalBottomSheet<Object?>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AdminEntrySheet(
        kind: AdminEntryKind.student,
        existingStudent: student,
      ),
    );
    if (result == null || !mounted) return;
    await context.read<AdminRepository>().updateStudent(result as AdminStudent);
  }

  Future<void> _postAnnouncement() async {
    final result = await showModalBottomSheet<Announcement?>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const PostAnnouncementSheet(),
    );
    if (result == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).announcementPosted),
      ),
    );
  }

  Future<void> _addRoute() async {
    final result = await showModalBottomSheet<BusRoute?>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const RouteEntrySheet(),
    );
    if (result == null || !mounted) return;
    await context.read<RouteRepository>().addRoute(
          name: result.name,
          from: result.from,
          to: result.to,
          departureMinutes: result.departureMinutes,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).routeAdded)),
    );
  }

  Future<void> _editRoute(BusRoute route) async {
    final result = await showModalBottomSheet<BusRoute?>(
      context: context,
      isScrollControlled: true,
      builder: (_) => RouteEntrySheet(existingRoute: route),
    );
    if (result == null || !mounted) return;
    await context.read<RouteRepository>().updateRoute(result);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).routeUpdated)),
    );
  }

  Future<void> _deleteRoute(BusRoute route) async {
    await _confirmDelete(
      label: route.name,
      onDelete: () async {
        await context.read<RouteRepository>().deleteRoute(route.id);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).routeDeleted)),
        );
      },
    );
  }

  Future<void> _confirmDelete({
    required String label,
    required Future<void> Function() onDelete,
  }) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteTitle(label)),
        content: Text(l10n.cannotUndo),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed == true) await onDelete();
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminRepository>();
    final routes = context.watch<RouteRepository>();
    final universityProfile =
        context.watch<UniversityProfileRepository>().profile;
    final l10n = AppLocalizations.of(context);

    final blocked = roleGateBlock(context,
        allowed: (role) => role.canUseOfficeTools, title: l10n.transportOffice);
    if (blocked != null) return blocked;
    return Scaffold(
      appBar: AppBar(
        leading: const HumrahBackButton(onDark: true),
        leadingWidth: 96,
        title: Text(l10n.transportOffice),
        actions: [
          IconButton(
            icon: const Icon(Icons.bar_chart),
            tooltip: l10n.reports,
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const AdminReportsScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.campaign),
            tooltip: l10n.postAnnouncement,
            onPressed: _postAnnouncement,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          tabs: [
            Tab(text: l10n.buses),
            Tab(text: l10n.drivers),
            Tab(text: l10n.students),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addEntry,
        icon: const Icon(Icons.add),
        label: Text(switch (_currentKind) {
          AdminEntryKind.bus => l10n.addBus,
          AdminEntryKind.driver => l10n.addDriver,
          AdminEntryKind.student => l10n.addStudent,
        }),
      ),
      body: PageContainer(
          padding: EdgeInsets.zero,
          child: ListView(
            padding: const EdgeInsets.all(AppTheme.spacing),
            children: [
              Row(
                children: [
                  _CountCard(label: l10n.buses, count: admin.busCount),
                  const SizedBox(width: 8),
                  _CountCard(label: l10n.drivers, count: admin.driverCount),
                  const SizedBox(width: 8),
                  _CountCard(label: l10n.students, count: admin.studentCount),
                  const SizedBox(width: 8),
                  _CountCard(label: l10n.routes, count: routes.routes.length),
                ],
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: universityProfile.brandColor,
                    child: Text(
                      universityProfile.monogram,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  title: Text(universityProfile.name),
                  subtitle: Text(
                    l10n.brandingTapToEdit(universityProfile.tagline),
                  ),
                  trailing: Icon(AppTheme.forwardChevron(context)),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const UniversityBrandingScreen(),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: Text(l10n.recordsStayOnDevice),
                  subtitle: Text(l10n.recordsStaySubtitle),
                ),
              ),
              const SizedBox(height: 16),
              const SizedBox(height: 16),
              SizedBox(
                height: _tabContentHeight(admin),
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _busList(admin),
                    _driverList(admin),
                    _studentList(admin),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.routes,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _addRoute,
                    icon: const Icon(Icons.add),
                    label: Text(l10n.addRoute),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(l10n.routesSampleNote),
              const SizedBox(height: 8),
              for (final route in routes.routes)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.route),
                    title: Text(route.name),
                    subtitle: Text(
                      '${route.from} — ${route.to}\n'
                      '${l10n.studentsOnRoute(
                        admin.studentsOnRoute(route.id).length,
                        route.departureLabel,
                      )}',
                    ),
                    isThreeLine: true,
                    trailing: route.isCustom
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _StatusChip(
                                label: l10n.customRouteLabel,
                                color: AppTheme.primaryTeal,
                              ),
                              IconButton(
                                icon: const Icon(Icons.edit_outlined),
                                tooltip: l10n.editTooltip(route.name),
                                onPressed: () => _editRoute(route),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline),
                                tooltip: l10n.deleteTooltip(route.name),
                                onPressed: () => _deleteRoute(route),
                              ),
                            ],
                          )
                        : _StatusChip(
                            label: l10n.customRouteLabel,
                            color: AppTheme.alertAmber,
                          ),
                    onTap: route.isCustom ? () => _editRoute(route) : null,
                  ),
                ),
              const SizedBox(height: 24),
              // Whole verification-code procedure lives inside Admin.
              Card(
                key: const Key('adminVerificationCodesCard'),
                child: ListTile(
                  leading: const Icon(Icons.key_outlined),
                  title: Text(l10n.adminVerificationCodes),
                  subtitle: Text(l10n.adminVerificationCodesBody),
                  isThreeLine: true,
                  trailing: Icon(AppTheme.forwardChevron(context)),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const InvitesScreen()),
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          )),
    );
  }

  /// Height for the tab area: tall enough for a few entries, so the
  /// routes section below stays reachable by scrolling.
  double _tabContentHeight(AdminRepository admin) {
    final longest = <int>[
      admin.busCount,
      admin.driverCount,
      admin.studentCount,
    ].reduce((a, b) => a > b ? a : b);
    return 96.0 + longest * 76.0;
  }

  Widget _emptyState(String text) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(text),
      ),
    );
  }

  Widget _busList(AdminRepository admin) {
    final l10n = AppLocalizations.of(context);
    if (admin.buses.isEmpty) {
      return _emptyState(l10n.noBusesYet);
    }
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: admin.buses.length,
      itemBuilder: (context, index) {
        final bus = admin.buses[index];
        return Card(
          child: ListTile(
            leading: const Icon(Icons.directions_bus),
            title: Text(bus.plateNumber),
            subtitle: Text(
              l10n.capacityRoute(bus.capacity, bus.routeName),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _StatusChip(
                  label: bus.statusLabel,
                  color:
                      bus.isActive ? AppTheme.onTimeGreen : AppTheme.alertAmber,
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: l10n.deleteTooltip(bus.plateNumber),
                  onPressed: () => _confirmDelete(
                    label: bus.plateNumber,
                    onDelete: () => admin.removeBus(bus.id),
                  ),
                ),
              ],
            ),
            onTap: () => _editBus(bus),
          ),
        );
      },
    );
  }

  Widget _driverList(AdminRepository admin) {
    final l10n = AppLocalizations.of(context);
    if (admin.drivers.isEmpty) {
      return _emptyState(l10n.noDriversYet);
    }
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: admin.drivers.length,
      itemBuilder: (context, index) {
        final driver = admin.drivers[index];
        return Card(
          child: ListTile(
            leading: const Icon(Icons.person),
            title: Text(driver.name),
            subtitle: Text(
              l10n.licenceBus(driver.licenceNo, driver.assignedBusPlate),
            ),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: l10n.deleteTooltip(driver.name),
              onPressed: () => _confirmDelete(
                label: driver.name,
                onDelete: () => admin.removeDriver(driver.id),
              ),
            ),
            onTap: () => _editDriver(driver),
          ),
        );
      },
    );
  }

  Widget _studentList(AdminRepository admin) {
    final l10n = AppLocalizations.of(context);
    if (admin.students.isEmpty) {
      return _emptyState(l10n.noStudentsYet);
    }
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: admin.students.length,
      itemBuilder: (context, index) {
        final student = admin.students[index];
        return Card(
          child: ListTile(
            leading: const Icon(Icons.school),
            title: Text(student.name),
            subtitle: Text('${student.studentId} • ${student.routeName}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _StatusChip(
                  label: student.feeLabel,
                  color: student.feePaid
                      ? AppTheme.onTimeGreen
                      : AppTheme.alertAmber,
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: l10n.deleteTooltip(student.name),
                  onPressed: () => _confirmDelete(
                    label: student.name,
                    onDelete: () => admin.removeStudent(student.id),
                  ),
                ),
              ],
            ),
            onTap: () => _editStudent(student),
          ),
        );
      },
    );
  }
}

class _CountCard extends StatelessWidget {
  const _CountCard({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Column(
            children: [
              Text(
                '$count',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Text(label, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppTheme.tagRadius),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}
