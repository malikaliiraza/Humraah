import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_localization.dart';
import '../../core/app_theme.dart';
import '../../core/page_container.dart';
import '../attendance/presentation/driver_mode_screen.dart';
import '../auth/auth_service.dart';
import '../tickets/presentation/qr_scan_screen.dart';
import '../tickets/presentation/trip_ticket_screen.dart';
import 'trip.dart';
import 'trip_repository.dart';
import '../../core/back_button.dart';

String roleLabel(AppLocalizations l10n, UserRole role) => switch (role) {
      UserRole.student => l10n.roleStudent,
      UserRole.parent => l10n.roleParent,
      UserRole.driver => l10n.roleDriver,
      UserRole.teacher => l10n.roleTeacher,
      UserRole.office => l10n.roleOffice,
    };

/// Trips tab. Admin creates trips and assigns each trip's driver,
/// teachers and students with separate codes. Everyone else sees
/// only the one trip their code opened.
class TripsScreen extends StatefulWidget {
  const TripsScreen({super.key});

  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends State<TripsScreen> {
  @override
  void initState() {
    super.initState();
    context.read<TripRepository>().load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = context.watch<AuthService>();
    final repo = context.watch<TripRepository>();
    final trips = repo.visibleTrips(auth);
    final isAdmin = auth.role == UserRole.office;
    return SingleChildScrollView(
      child: PageContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(isAdmin ? l10n.tripsTitle : l10n.myTrip),
            Text(isAdmin ? l10n.adminTripsBody : l10n.yourTripBody),
            const SizedBox(height: 12),
            if (isAdmin)
              ElevatedButton.icon(
                key: const Key('createTripButton'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const TripFormScreen()),
                ),
                icon: const Icon(Icons.add),
                label: Text(l10n.createTrip),
                style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52)),
              ),
            const SizedBox(height: 12),
            if (trips.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.noTripsYet,
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 6),
                      Text(l10n.noTripsBody),
                    ],
                  ),
                ),
              ),
            for (final trip in trips) ...[
              Card(
                child: ListTile(
                  leading: const Icon(Icons.directions_bus,
                      color: AppTheme.primaryTeal),
                  title: Text(trip.title,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                      '${trip.routeName} · ${trip.from} → ${trip.to}\n'
                      '${trip.date.day}/${trip.date.month}/${trip.date.year} · '
                      '${trip.departureTime} · ${l10n.tripBus}: ${trip.busNumber}'
                      '${trip.driverName.isEmpty ? '' : ' · ${trip.driverName}'}'),
                  isThreeLine: true,
                  trailing: _StatusChip(trip.status),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => TripDetailScreen(tripId: trip.tripId)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.status);
  final String status;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = switch (status) {
      'cancelled' => l10n.tripCancelled,
      'completed' => l10n.tripCompleted,
      _ => l10n.tripActive,
    };
    return Chip(label: Text(label));
  }
}

/// Create or edit a trip (Admin only).
class TripFormScreen extends StatefulWidget {
  const TripFormScreen({this.trip, super.key});
  final HumrahTrip? trip;

  @override
  State<TripFormScreen> createState() => _TripFormScreenState();
}

class _TripFormScreenState extends State<TripFormScreen> {
  late final _destination =
      TextEditingController(text: widget.trip?.destination);
  late final _purpose = TextEditingController(text: widget.trip?.purpose);
  late final _departure =
      TextEditingController(text: widget.trip?.departureTime ?? '8:00 AM');
  late final _return =
      TextEditingController(text: widget.trip?.returnTime ?? '2:00 PM');
  late final _route = TextEditingController(text: widget.trip?.routeName);
  late final _from = TextEditingController(text: widget.trip?.from);
  late final _to = TextEditingController(text: widget.trip?.to);
  late final _stops =
      TextEditingController(text: widget.trip?.stops.join(', '));
  late final _bus = TextEditingController(text: widget.trip?.busNumber);
  late DateTime _date = widget.trip?.date ?? DateTime.now();
  String? _error;

  @override
  void dispose() {
    for (final c in [
      _destination,
      _purpose,
      _departure,
      _return,
      _route,
      _from,
      _to,
      _stops,
      _bus
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    if ([_destination, _route, _from, _to, _bus]
        .any((c) => c.text.trim().isEmpty)) {
      setState(() => _error = l10n.fillTripFields);
      return;
    }
    final auth = context.read<AuthService>();
    final repo = context.read<TripRepository>();
    final stops = _stops.text
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (widget.trip == null) {
      await repo.createTrip(
        auth: auth,
        destination: _destination.text,
        purpose: _purpose.text,
        date: _date,
        departureTime: _departure.text,
        returnTime: _return.text,
        routeName: _route.text,
        from: _from.text,
        to: _to.text,
        stops: stops,
        busNumber: _bus.text,
      );
    } else {
      await repo.updateTrip(widget.trip!.copyWith(
        destination: _destination.text.trim(),
        purpose: _purpose.text.trim(),
        date: _date,
        departureTime: _departure.text.trim(),
        returnTime: _return.text.trim(),
        routeName: _route.text.trim(),
        from: _from.text.trim(),
        to: _to.text.trim(),
        stops: stops,
        busNumber: _bus.text.trim(),
      ));
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.tripSaved)));
    Navigator.of(context).pop();
  }

  Widget _field(TextEditingController c, String label, {Key? key}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        key: key,
        controller: c,
        decoration: InputDecoration(
            labelText: label, border: const OutlineInputBorder()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
          leading: const HumrahBackButton(onDark: true),
          leadingWidth: 96,
          title: Text(widget.trip == null ? l10n.createTrip : l10n.editTrip)),
      body: SingleChildScrollView(
        child: PageContainer(
          maxWidth: 640,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field(_destination, l10n.tripDestination,
                  key: const Key('tripDestinationField')),
              _field(_purpose, l10n.tripPurpose),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.tripDate),
                subtitle: Text('${_date.day}/${_date.month}/${_date.year}'),
                trailing: const Icon(Icons.calendar_month_outlined),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate:
                        DateTime.now().subtract(const Duration(days: 30)),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null) setState(() => _date = picked);
                },
              ),
              Row(children: [
                Expanded(child: _field(_departure, l10n.departureTime)),
                const SizedBox(width: 12),
                Expanded(child: _field(_return, l10n.returnTime)),
              ]),
              _field(_route, l10n.tripRouteName,
                  key: const Key('tripRouteField')),
              Row(children: [
                Expanded(
                    child: _field(_from, l10n.tripFrom,
                        key: const Key('tripFromField'))),
                const SizedBox(width: 12),
                Expanded(
                    child: _field(_to, l10n.tripTo,
                        key: const Key('tripToField'))),
              ]),
              _field(_stops, l10n.tripStops),
              _field(_bus, l10n.tripBus, key: const Key('tripBusField')),
              if (_error != null) ...[
                Text(_error!,
                    style: const TextStyle(color: AppTheme.dangerRed)),
                const SizedBox(height: 12),
              ],
              ElevatedButton(
                key: const Key('saveTripButton'),
                onPressed: _save,
                style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52)),
                child: Text(l10n.saveTrip),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One trip: details, assigned people and codes (Admin), and the
/// role actions for this trip only.
class TripDetailScreen extends StatelessWidget {
  const TripDetailScreen({required this.tripId, super.key});
  final String tripId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = context.watch<AuthService>();
    final repo = context.watch<TripRepository>();
    final trip = repo.tripById(tripId);
    if (trip == null) {
      return Scaffold(
        appBar: AppBar(
            leading: const HumrahBackButton(onDark: true),
            leadingWidth: 96,
            title: Text(l10n.myTrip)),
        body: Center(child: Text(l10n.noTripsYet)),
      );
    }
    final isAdmin = auth.role == UserRole.office;
    final assignments = repo.assignmentsForTrip(tripId);
    return Scaffold(
      appBar: AppBar(
          leading: const HumrahBackButton(onDark: true),
          leadingWidth: 96,
          title: Text(trip.destination)),
      body: SingleChildScrollView(
        child: PageContainer(
          maxWidth: 720,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                          child: Text(trip.title,
                              style: Theme.of(context).textTheme.titleLarge),
                        ),
                        _StatusChip(trip.status),
                      ]),
                      const SizedBox(height: 8),
                      Text('${trip.routeName} · ${trip.from} → ${trip.to}'),
                      Text(
                          '${trip.date.day}/${trip.date.month}/${trip.date.year} · '
                          '${trip.departureTime} – ${trip.returnTime}'),
                      Text('${l10n.tripBus}: ${trip.busNumber}'
                          '${trip.driverName.isEmpty ? '' : ' · ${trip.driverName}'}'),
                      if (trip.stops.isNotEmpty)
                        Text('${l10n.stopsLabel}: ${trip.stops.join(' · ')}'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (auth.role == UserRole.student || auth.role == UserRole.parent)
                ElevatedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const TripTicketScreen()),
                  ),
                  icon: const Icon(Icons.qr_code_2),
                  label: Text(l10n.viewMyTicket),
                  style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52)),
                ),
              if (auth.role == UserRole.teacher || isAdmin)
                ElevatedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const QrScanScreen()),
                  ),
                  icon: const Icon(Icons.qr_code_scanner),
                  label: Text(l10n.verifyTripTickets),
                  style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52)),
                ),
              if (auth.role == UserRole.driver || isAdmin) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const DriverModeScreen()),
                  ),
                  icon: const Icon(Icons.my_location),
                  label: Text(l10n.shareTripLocation),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: Colors.white),
                ),
              ],
              if (isAdmin) ...[
                SectionTitle(l10n.assignPerson),
                _AssignForm(trip: trip),
                SectionTitle(l10n.assignedPeople),
                if (assignments.isEmpty) Text(l10n.noTripsBody),
                for (final a in assignments)
                  Card(
                    child: ListTile(
                      leading: Icon(switch (a.role) {
                        UserRole.student => Icons.school,
                        UserRole.teacher => Icons.verified_user_outlined,
                        UserRole.driver => Icons.directions_bus,
                        UserRole.parent => Icons.family_restroom,
                        UserRole.office => Icons.admin_panel_settings,
                      }),
                      title:
                          Text('${a.personName} · ${roleLabel(l10n, a.role)}'),
                      subtitle: Text(
                          '${a.identifier}\n${a.code} · ${switch (a.statusKey) {
                        'revoked' => l10n.codeStatusRevoked,
                        'redeemed' => l10n.codeStatusRedeemed,
                        _ => l10n.codeStatusActive,
                      }}'
                          '${a.parentCode == null ? '' : '\n${l10n.parentCodeForStudent}: ${a.parentCode}'}'),
                      isThreeLine: true,
                      trailing: PopupMenuButton<String>(
                        onSelected: (v) async {
                          final repo = context.read<TripRepository>();
                          switch (v) {
                            case 'copy':
                              await Clipboard.setData(
                                  ClipboardData(text: a.code));
                            case 'regen':
                              await repo.regenerateCode(a.assignmentId);
                            case 'revoke':
                              await repo.revokeCode(a.assignmentId);
                            case 'remove':
                              await repo.removeAssignment(a.assignmentId);
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                              value: 'copy', child: Text('Copy code')),
                          PopupMenuItem(
                              value: 'regen', child: Text(l10n.regenerateCode)),
                          PopupMenuItem(
                              value: 'revoke', child: Text(l10n.revokeCode)),
                          PopupMenuItem(
                              value: 'remove',
                              child: Text(l10n.removeAssignment)),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => TripFormScreen(trip: trip)),
                    ),
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(l10n.editTrip),
                  ),
                  OutlinedButton.icon(
                    onPressed: () =>
                        repo.updateTrip(trip.copyWith(status: 'completed')),
                    icon: const Icon(Icons.check_circle_outline),
                    label: Text(l10n.completeTrip),
                  ),
                  OutlinedButton.icon(
                    onPressed: () =>
                        repo.updateTrip(trip.copyWith(status: 'cancelled')),
                    icon: const Icon(Icons.cancel_outlined),
                    label: Text(l10n.cancelTrip),
                  ),
                ]),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _AssignForm extends StatefulWidget {
  const _AssignForm({required this.trip});
  final HumrahTrip trip;

  @override
  State<_AssignForm> createState() => _AssignFormState();
}

class _AssignFormState extends State<_AssignForm> {
  final _name = TextEditingController();
  final _identifier = TextEditingController();
  final _seat = TextEditingController();
  final _amount = TextEditingController();
  UserRole _role = UserRole.student;
  bool _feePaid = false;
  String? _error;
  String? _lastCode;

  @override
  void dispose() {
    _name.dispose();
    _identifier.dispose();
    _seat.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _assign() async {
    final l10n = AppLocalizations.of(context);
    if (_name.text.trim().isEmpty || _identifier.text.trim().isEmpty) {
      setState(() => _error = l10n.fillPersonFields);
      return;
    }
    final assignment = await context.read<TripRepository>().assignPerson(
          auth: context.read<AuthService>(),
          trip: widget.trip,
          personName: _name.text,
          identifier: _identifier.text,
          role: _role,
          email: _identifier.text.contains('@') ? _identifier.text : '',
          seat: _seat.text.trim().isEmpty ? null : _seat.text.trim(),
          paymentPaid: _feePaid,
          paymentAmountPkr: int.tryParse(_amount.text.trim()) ?? 0,
        );
    if (!mounted) return;
    setState(() {
      _error = null;
      _lastCode = assignment.code;
      _name.clear();
      _identifier.clear();
      _seat.clear();
      _amount.clear();
    });
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.personAssigned)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<UserRole>(
              key: const Key('assignRoleField'),
              initialValue: _role,
              decoration: InputDecoration(
                  labelText: l10n.roleTitle,
                  border: const OutlineInputBorder()),
              items: [
                for (final role in [
                  UserRole.student,
                  UserRole.teacher,
                  UserRole.driver,
                  UserRole.parent,
                ])
                  DropdownMenuItem(
                      value: role, child: Text(roleLabel(l10n, role))),
              ],
              onChanged: (v) => setState(() => _role = v ?? UserRole.student),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('assignNameField'),
              controller: _name,
              decoration: InputDecoration(
                  labelText: l10n.personName,
                  border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('assignIdField'),
              controller: _identifier,
              decoration: InputDecoration(
                  labelText: l10n.personIdOrEmail,
                  border: const OutlineInputBorder()),
            ),
            if (_role == UserRole.student) ...[
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _seat,
                    decoration: InputDecoration(
                        labelText: l10n.seatField,
                        border: const OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _amount,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                        labelText: l10n.paymentAmountField,
                        border: const OutlineInputBorder()),
                  ),
                ),
              ]),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.feePaidField),
                value: _feePaid,
                onChanged: (v) => setState(() => _feePaid = v),
              ),
            ],
            if (_error != null) ...[
              Text(_error!, style: const TextStyle(color: AppTheme.dangerRed)),
              const SizedBox(height: 8),
            ],
            if (_lastCode != null) ...[
              SelectableText(_lastCode!,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
            ],
            ElevatedButton.icon(
              key: const Key('assignPersonButton'),
              onPressed: _assign,
              icon: const Icon(Icons.key_outlined),
              label: Text(l10n.assignAndCode),
              style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52)),
            ),
          ],
        ),
      ),
    );
  }
}
