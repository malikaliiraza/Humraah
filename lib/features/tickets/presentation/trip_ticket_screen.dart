import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/app_localization.dart';
import '../../../core/app_theme.dart';
import '../../../core/page_container.dart';
import '../../../core/role_gate.dart';
import '../../auth/auth_service.dart';
import '../../routes/data/repositories/route_repository.dart';
import '../../workspace/workspace_service.dart';
import '../data/trip_ticket_repository.dart';
import '../domain/trip_ticket.dart';

/// Unique trip ticket with a dynamic, rotating QR.
///
/// Student/parent see only their own ticket; office allots tickets and
/// sees all; teacher sees duplicate-scan alerts. The QR rotates every
/// 30 seconds with a countdown and live clock, so a screenshot goes
/// stale visibly and its code stops validating.
class TripTicketScreen extends StatefulWidget {
  const TripTicketScreen({super.key});

  @override
  State<TripTicketScreen> createState() => _TripTicketScreenState();
}

class _TripTicketScreenState extends State<TripTicketScreen> {
  final TripTicketRepository _repo = const TripTicketRepository();
  List<TripTicket> _tickets = <TripTicket>[];
  List<DuplicateScanAlert> _alerts = <DuplicateScanAlert>[];
  bool _loading = true;
  Timer? _timer;
  DateTime _now = DateTime.now();

  final _nameController = TextEditingController();
  final _idController = TextEditingController();
  final _seatController = TextEditingController();
  final _amountController = TextEditingController();
  String? _routeId;
  bool _paid = false;
  String? _parentCode;
  final _parentCodeController = TextEditingController();
  String? _parentMessage;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _nameController.dispose();
    _idController.dispose();
    _seatController.dispose();
    _amountController.dispose();
    _parentCodeController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final auth = context.read<AuthService>();
    final tickets = await _repo.visibleTickets(auth);
    final alerts = await _repo.alerts();
    String? parentCode;
    if (tickets.isNotEmpty && auth.role != UserRole.parent) {
      final workspace = await WorkspaceService().workspace();
      final link = await ParentLinkService().codeForStudent(
        tickets.first.studentId,
        workspace?.universityId ?? UniversityWorkspace.demo.universityId,
      );
      parentCode = link.code;
    }
    if (mounted) {
      setState(() {
        _tickets = tickets;
        _alerts = alerts;
        _parentCode = parentCode;
        _loading = false;
      });
    }
  }

  Future<void> _allot() async {
    final auth = context.read<AuthService>();
    final routes = context.read<RouteRepository>().routes;
    final route = routes.where((r) => r.id == _routeId).firstOrNull;
    if (route == null ||
        _nameController.text.trim().isEmpty ||
        _idController.text.trim().isEmpty) {
      return;
    }
    final ticket = await _repo.allotTicket(
      auth: auth,
      studentName: _nameController.text.trim(),
      studentId: _idController.text.trim(),
      routeId: route.id,
      routeName: route.name,
      from: route.from,
      to: route.to,
      tripAt: DateTime.now().add(const Duration(hours: 2)),
      seat: _seatController.text.trim().isEmpty
          ? null
          : _seatController.text.trim(),
      paymentPaid: _paid,
      paymentAmountPkr: int.tryParse(_amountController.text.trim()) ?? 0,
    );
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(
              AppLocalizations.of(context).ticketAllotted(ticket.ticketId))),
    );
  }

  Future<void> _bookOwnSeat() async {
    final auth = context.read<AuthService>();
    final routes = context.read<RouteRepository>().routes;
    if (routes.isEmpty) return;
    final route = routes.first;
    await _repo.allotTicket(
      auth: auth,
      studentName: auth.displayName ?? auth.verifiedIdentifier ?? '',
      studentId: auth.verifiedIdentifier ?? '',
      routeId: route.id,
      routeName: route.name,
      from: route.from,
      to: route.to,
      tripAt: DateTime.now().add(const Duration(hours: 2)),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = context.watch<AuthService>();
    final role = auth.role ?? UserRole.student;
    final routes = context.watch<RouteRepository>().routes;
    final showSample = auth.isDemo && _tickets.isEmpty;
    final tickets = showSample ? [TripTicket.sample()] : _tickets;
    return Scaffold(
      appBar: AppBar(
        title: Text(role == UserRole.office || role == UserRole.teacher
            ? l10n.tripTickets
            : l10n.myTicket),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              child: PageContainer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (tickets.isEmpty) ...[
                      Text(l10n.ticketNoneYet),
                      if (auth.isVerified && role == UserRole.student) ...[
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _bookOwnSeat,
                          child: Text(l10n.ticketBookSeat),
                        ),
                      ],
                      const SizedBox(height: 16),
                    ],
                    for (final ticket in tickets) ...[
                      _TicketCard(ticket: ticket, now: _now),
                      const SizedBox(height: 16),
                    ],
                    if (_parentCode != null && role != UserRole.parent) ...[
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.parentLinkCode(_parentCode!),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              Text(l10n.parentLinkNote),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (role == UserRole.parent) ...[
                      TextField(
                        controller: _parentCodeController,
                        textCapitalization: TextCapitalization.characters,
                        decoration: InputDecoration(
                          labelText: l10n.parentLinkEnter,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () async {
                          final result = await ParentLinkService().redeem(
                            _parentCodeController.text,
                            auth.email ?? 'demo-parent',
                          );
                          if (!mounted) return;
                          setState(() {
                            _parentMessage = result.error == null
                                ? l10n.parentLinkOk
                                : l10n.parentLinkError;
                          });
                          if (result.error == null) await _load();
                        },
                        child: Text(l10n.parentLinkButton),
                      ),
                      if (_parentMessage != null) ...[
                        const SizedBox(height: 8),
                        Text(_parentMessage!),
                      ],
                      const SizedBox(height: 16),
                    ],
                    if (role == UserRole.office) ...[
                      const Divider(),
                      Text(l10n.ticketAllotTitle,
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _nameController,
                        decoration: InputDecoration(
                          labelText: l10n.fullName,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _idController,
                        decoration: InputDecoration(
                          labelText: l10n.studentIdHint,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _routeId,
                        decoration: InputDecoration(
                          labelText: l10n.busRouteField,
                          border: const OutlineInputBorder(),
                        ),
                        items: [
                          for (final route in routes)
                            DropdownMenuItem(
                              value: route.id,
                              child: Text(
                                  '${route.name} — ${route.from} to ${route.to}'),
                            ),
                        ],
                        onChanged: (v) => setState(() => _routeId = v),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _seatController,
                        decoration: InputDecoration(
                          labelText: l10n.ticketSeat(''),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _amountController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: l10n.semesterFeeField,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.feePaidToggle),
                        value: _paid,
                        onChanged: (v) => setState(() => _paid = v),
                      ),
                      ElevatedButton(
                        onPressed: _allot,
                        child: Text(l10n.ticketAllotButton),
                      ),
                      const SizedBox(height: 24),
                    ],
                    if ((role == UserRole.teacher || role == UserRole.office) &&
                        _alerts.isNotEmpty) ...[
                      Text(l10n.duplicateAlertsTitle,
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      for (final alert in _alerts)
                        Card(
                          child: ListTile(
                            leading: const Icon(Icons.warning_amber,
                                color: AppTheme.dangerRed),
                            title: Text(l10n.scanTicketDuplicateAlert(
                              alert.studentName,
                              alert.studentId,
                              AppLocalizations.current
                                  .dateLabel(alert.scannedAt),
                            )),
                            subtitle: Text(alert.ticketId),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({required this.ticket, required this.now});
  final TripTicket ticket;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final clock =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(
              ticket.studentName,
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            Text('${ticket.studentId} · ${ticket.ticketId}'),
            const SizedBox(height: 4),
            Text(
              clock,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppTheme.primaryTeal,
              ),
            ),
            const SizedBox(height: 12),
            Stack(
              alignment: Alignment.center,
              children: [
                QrImageView(
                  data: ticket.qrPayload(now),
                  version: QrVersions.auto,
                  size: 220,
                  backgroundColor: Colors.white,
                ),
                if (ticket.isSample)
                  Transform.rotate(
                    angle: -0.5,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 4),
                      decoration: BoxDecoration(
                        border: Border.all(color: AppTheme.dangerRed, width: 3),
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                      child: Text(
                        l10n.passSampleWatermark,
                        style: const TextStyle(
                          color: AppTheme.dangerRed,
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(l10n.ticketNewCodeIn(TripTicket.secondsLeftInWindow(now))),
            Text(l10n.ticketRotatesNote, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            Text('${ticket.routeName} · ${ticket.from} → ${ticket.to}'),
            Text(AppLocalizations.current.dateLabel(ticket.tripAt)),
            if (ticket.seat != null) Text(l10n.ticketSeat(ticket.seat!)),
            Text(
              ticket.paymentPaid
                  ? l10n.ticketPaymentPaid(ticket.paymentAmountPkr)
                  : l10n.ticketPaymentUnpaid(ticket.paymentAmountPkr),
              style: TextStyle(
                color: ticket.paymentPaid
                    ? AppTheme.onTimeGreen
                    : AppTheme.dangerRed,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              ticket.isUsed ? l10n.ticketUsed : l10n.ticketActive,
              style: TextStyle(
                color:
                    ticket.isUsed ? AppTheme.dangerRed : AppTheme.onTimeGreen,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Teacher/conductor entry is the existing scanner; this alias keeps
/// imports simple for role tools.
typedef TeacherScanGate = RoleGate;
