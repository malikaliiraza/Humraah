import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_localization.dart';
import '../../routes/data/models/bus_route.dart';
import '../../routes/data/repositories/route_repository.dart';
import '../data/admin_repository.dart';
import '../models/admin_bus.dart';
import '../models/admin_driver.dart';
import '../models/admin_student.dart';

/// Which kind of record the admin entry sheet is adding or editing.
enum AdminEntryKind { bus, driver, student }

/// Bottom-sheet form for adding or editing one admin record.
///
/// Pops with the created or updated [AdminBus], [AdminDriver] or
/// [AdminStudent] on save, or null when the sheet is dismissed. Required
/// fields are validated; invalid input shows the field errors and a
/// SnackBar, and nothing is saved.
class AdminEntrySheet extends StatefulWidget {
  const AdminEntrySheet({
    required this.kind,
    this.existingBus,
    this.existingDriver,
    this.existingStudent,
    super.key,
  });

  final AdminEntryKind kind;
  final AdminBus? existingBus;
  final AdminDriver? existingDriver;
  final AdminStudent? existingStudent;

  bool get isEditing {
    return existingBus != null ||
        existingDriver != null ||
        existingStudent != null;
  }

  @override
  State<AdminEntrySheet> createState() => _AdminEntrySheetState();
}

class _AdminEntrySheetState extends State<AdminEntrySheet> {
  final _formKey = GlobalKey<FormState>();
  final _firstController = TextEditingController();
  final _secondController = TextEditingController();
  final _thirdController = TextEditingController();
  final _fourthController = TextEditingController();

  String? _selectedRouteId;
  String? _selectedBusId;
  bool _isActive = true;
  bool _feePaid = false;

  @override
  void initState() {
    super.initState();
    switch (widget.kind) {
      case AdminEntryKind.bus:
        final bus = widget.existingBus;
        _firstController.text = bus?.plateNumber ?? '';
        _secondController.text = bus?.capacity.toString() ?? '';
        _selectedRouteId = bus?.routeId;
        _isActive = bus?.isActive ?? true;
      case AdminEntryKind.driver:
        final driver = widget.existingDriver;
        _firstController.text = driver?.name ?? '';
        _secondController.text = driver?.phone ?? '';
        _thirdController.text = driver?.licenceNo ?? '';
        _selectedBusId = driver?.assignedBusId;
      case AdminEntryKind.student:
        final student = widget.existingStudent;
        _firstController.text = student?.name ?? '';
        _secondController.text = student?.studentId ?? '';
        _thirdController.text = student?.phone ?? '';
        _fourthController.text = student?.passSerial ??
            'HUM-${100000 + Random.secure().nextInt(900000)}';
        _selectedRouteId = student?.routeId;
        _feePaid = student?.feePaid ?? false;
    }
    // A new student needs a route; default to the first one so the form
    // is ready to save. Existing students already carry theirs.
    if (widget.kind == AdminEntryKind.student && _selectedRouteId == null) {
      final routes = context.read<RouteRepository>().routes;
      if (routes.isNotEmpty) _selectedRouteId = routes.first.id;
    }
  }

  @override
  void dispose() {
    _firstController.dispose();
    _secondController.dispose();
    _thirdController.dispose();
    _fourthController.dispose();
    super.dispose();
  }

  String? _requiredValidator(String? value, String label) {
    if (value == null || value.trim().isEmpty) {
      return AppLocalizations.of(context).requiredField(label);
    }
    return null;
  }

  String? _capacityValidator(String? value) {
    final l10n = AppLocalizations.of(context);
    final parsed = int.tryParse(value?.trim() ?? '');
    if (parsed == null) return l10n.capacityMustBeNumber;
    if (parsed <= 0) return l10n.capacityMustBeMoreThanZero;
    return null;
  }

  void _save() {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).fixFields),
        ),
      );
      return;
    }
    final admin = context.read<AdminRepository>();
    switch (widget.kind) {
      case AdminEntryKind.bus:
        final route = _selectedRouteId == null
            ? null
            : context
                .read<RouteRepository>()
                .routes
                .firstWhere((r) => r.id == _selectedRouteId);
        Navigator.of(context).pop(
          AdminBus(
            id: widget.existingBus?.id ?? admin.nextId('BUS'),
            plateNumber: _firstController.text.trim(),
            capacity: int.parse(_secondController.text.trim()),
            routeId: route?.id,
            routeName: route?.name,
            isActive: _isActive,
          ),
        );
      case AdminEntryKind.driver:
        final bus = _selectedBusId == null
            ? null
            : admin.buses.firstWhere((b) => b.id == _selectedBusId);
        Navigator.of(context).pop(
          AdminDriver(
            id: widget.existingDriver?.id ?? admin.nextId('DRV'),
            name: _firstController.text.trim(),
            phone: _secondController.text.trim(),
            licenceNo: _thirdController.text.trim(),
            assignedBusId: bus?.id,
            assignedBusPlate: bus?.plateNumber,
          ),
        );
      case AdminEntryKind.student:
        if (_selectedRouteId == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppLocalizations.of(context).pickRoute),
            ),
          );
          return;
        }
        final route = context
            .read<RouteRepository>()
            .routes
            .firstWhere((r) => r.id == _selectedRouteId);
        Navigator.of(context).pop(
          AdminStudent(
            id: widget.existingStudent?.id ?? admin.nextId('STU'),
            name: _firstController.text.trim(),
            studentId: _secondController.text.trim(),
            routeId: route.id,
            routeName: route.name,
            phone: _thirdController.text.trim(),
            feePaid: _feePaid,
            passSerial: _fourthController.text.trim(),
          ),
        );
    }
  }

  String get _title {
    final l10n = AppLocalizations.of(context);
    final editing = widget.isEditing;
    switch (widget.kind) {
      case AdminEntryKind.bus:
        return editing ? l10n.editBusTitle : l10n.addBusTitle;
      case AdminEntryKind.driver:
        return editing ? l10n.editDriverTitle : l10n.addDriverTitle;
      case AdminEntryKind.student:
        return editing ? l10n.editStudentTitle : l10n.addStudentTitle;
    }
  }

  @override
  Widget build(BuildContext context) {
    final routes = context.watch<RouteRepository>().routes;
    final buses = context.watch<AdminRepository>().buses;
    final l10n = AppLocalizations.of(context);

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              ..._fields(routes, buses),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _save,
                child: Text(widget.isEditing
                    ? l10n.saveChanges
                    : widget.kind == AdminEntryKind.student
                        ? l10n.issuePassButton
                        : l10n.add),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _fields(
    List<BusRoute> routes,
    List<AdminBus> buses,
  ) {
    final l10n = AppLocalizations.of(context);
    switch (widget.kind) {
      case AdminEntryKind.bus:
        return <Widget>[
          TextFormField(
            controller: _firstController,
            decoration: InputDecoration(labelText: l10n.plateNumber),
            textCapitalization: TextCapitalization.characters,
            validator: (value) => _requiredValidator(value, l10n.plateNumber),
          ),
          TextFormField(
            controller: _secondController,
            decoration: InputDecoration(labelText: l10n.capacitySeats),
            keyboardType: TextInputType.number,
            validator: _capacityValidator,
          ),
          DropdownButtonFormField<String?>(
            initialValue: _selectedRouteId,
            decoration: InputDecoration(labelText: l10n.route),
            items: <DropdownMenuItem<String?>>[
              DropdownMenuItem<String?>(
                value: null,
                child: Text(l10n.noRoute),
              ),
              for (final route in routes)
                DropdownMenuItem<String?>(
                  value: route.id,
                  child: Text(route.name),
                ),
            ],
            onChanged: (value) {
              setState(() => _selectedRouteId = value);
            },
          ),
          SwitchListTile(
            title: Text(l10n.active),
            subtitle: Text(l10n.inactiveBusesNote),
            value: _isActive,
            onChanged: (value) => setState(() => _isActive = value),
          ),
        ];
      case AdminEntryKind.driver:
        return <Widget>[
          TextFormField(
            controller: _firstController,
            decoration: InputDecoration(labelText: l10n.fullName),
            textCapitalization: TextCapitalization.words,
            validator: (value) => _requiredValidator(value, l10n.name),
          ),
          TextFormField(
            controller: _secondController,
            decoration: InputDecoration(labelText: l10n.phone),
            keyboardType: TextInputType.phone,
          ),
          TextFormField(
            controller: _thirdController,
            decoration: InputDecoration(labelText: l10n.licenceNumber),
            validator: (value) => _requiredValidator(value, l10n.licenceNumber),
          ),
          DropdownButtonFormField<String?>(
            initialValue: _selectedBusId,
            decoration: InputDecoration(labelText: l10n.assignedBus),
            items: <DropdownMenuItem<String?>>[
              DropdownMenuItem<String?>(
                value: null,
                child: Text(l10n.noBus),
              ),
              for (final bus in buses)
                DropdownMenuItem<String?>(
                  value: bus.id,
                  child: Text(bus.plateNumber),
                ),
            ],
            onChanged: (value) {
              setState(() => _selectedBusId = value);
            },
          ),
        ];
      case AdminEntryKind.student:
        return <Widget>[
          TextFormField(
            controller: _firstController,
            decoration: InputDecoration(labelText: l10n.fullName),
            textCapitalization: TextCapitalization.words,
            validator: (value) => _requiredValidator(value, l10n.name),
          ),
          TextFormField(
            controller: _secondController,
            decoration: InputDecoration(labelText: l10n.studentIdHint),
            validator: (value) =>
                _requiredValidator(value, l10n.passRowStudentId),
          ),
          TextFormField(
            controller: _thirdController,
            decoration: InputDecoration(labelText: l10n.phone),
            keyboardType: TextInputType.phone,
          ),
          TextFormField(
            controller: _fourthController,
            decoration: InputDecoration(
              labelText: l10n.passSerialOptional,
              hintText: l10n.passSerialHint,
            ),
            textCapitalization: TextCapitalization.characters,
          ),
          DropdownButtonFormField<String?>(
            initialValue: _selectedRouteId,
            decoration: InputDecoration(labelText: l10n.route),
            items: <DropdownMenuItem<String?>>[
              for (final route in routes)
                DropdownMenuItem<String?>(
                  value: route.id,
                  child: Text(route.name),
                ),
            ],
            onChanged: (value) {
              setState(() => _selectedRouteId = value);
            },
          ),
          SwitchListTile(
            title: Text(l10n.semesterFeePaid),
            subtitle: Text(l10n.markPaidNote),
            value: _feePaid,
            onChanged: (value) => setState(() => _feePaid = value),
          ),
        ];
    }
  }
}
