import 'package:flutter/material.dart';

import '../../../core/app_localization.dart';
import '../../../core/app_theme.dart';
import '../../routes/data/models/bus_route.dart';

/// Bottom-sheet form for adding or editing one custom route.
///
/// Pops with the route definition on save, or null when the sheet is
/// dismissed. A new route pops with an empty id and the dashboard asks
/// the repository to add it, which assigns the real id; an edited route
/// keeps its existing id. Fields are validated with
/// [BusRoute.validate]; invalid input shows the field errors and a
/// SnackBar, and nothing is saved.
class RouteEntrySheet extends StatefulWidget {
  const RouteEntrySheet({this.existingRoute, super.key});

  /// The custom route being edited, or null when adding a new one.
  final BusRoute? existingRoute;

  bool get isEditing => existingRoute != null;

  @override
  State<RouteEntrySheet> createState() => _RouteEntrySheetState();
}

class _RouteEntrySheetState extends State<RouteEntrySheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _fromController = TextEditingController();
  final _toController = TextEditingController();

  /// Departure as minutes after midnight, picked with [showTimePicker].
  /// A new route starts at 8:00 AM, a common first departure.
  late int _departureMinutes;

  @override
  void initState() {
    super.initState();
    final route = widget.existingRoute;
    _nameController.text = route?.name ?? '';
    _fromController.text = route?.from ?? '';
    _toController.text = route?.to ?? '';
    _departureMinutes = route?.departureMinutes ?? 480;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _fromController.dispose();
    _toController.dispose();
    super.dispose();
  }

  List<BusRouteValidationError> get _errors {
    return BusRoute.validate(
      name: _nameController.text,
      from: _fromController.text,
      to: _toController.text,
      departureMinutes: _departureMinutes,
    );
  }

  String? _nameValidator(String? value) {
    final l10n = AppLocalizations.of(context);
    if (_errors.contains(BusRouteValidationError.nameEmpty)) {
      return l10n.requiredField(l10n.routeNameField);
    }
    if (_errors.contains(BusRouteValidationError.nameTooLong)) {
      return l10n.routeNameTooLong(BusRoute.maxNameLength);
    }
    return null;
  }

  String? _fromValidator(String? value) {
    final l10n = AppLocalizations.of(context);
    if (_errors.contains(BusRouteValidationError.fromEmpty)) {
      return l10n.requiredField(l10n.routeFromField);
    }
    if (_errors.contains(BusRouteValidationError.fromTooLong)) {
      return l10n.routePlaceTooLong(
        l10n.routeFromField,
        BusRoute.maxPlaceLength,
      );
    }
    return null;
  }

  String? _toValidator(String? value) {
    final l10n = AppLocalizations.of(context);
    if (_errors.contains(BusRouteValidationError.toEmpty)) {
      return l10n.requiredField(l10n.routeToField);
    }
    if (_errors.contains(BusRouteValidationError.toTooLong)) {
      return l10n.routePlaceTooLong(
        l10n.routeToField,
        BusRoute.maxPlaceLength,
      );
    }
    return null;
  }

  Future<void> _pickDepartureTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _departureMinutes ~/ 60,
        minute: _departureMinutes % 60,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _departureMinutes = picked.hour * 60 + picked.minute;
    });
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
    Navigator.of(context).pop(
      BusRoute(
        id: widget.existingRoute?.id ?? '',
        name: _nameController.text.trim(),
        from: _fromController.text.trim(),
        to: _toController.text.trim(),
        departureMinutes: _departureMinutes,
        isCustom: true,
        observedDelaysMinutes:
            widget.existingRoute?.observedDelaysMinutes ?? const <int>[],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final departureLabel = l10n.time12h(
      DateTime(2026, 1, 1, _departureMinutes ~/ 60, _departureMinutes % 60),
    );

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
              Text(
                widget.isEditing ? l10n.editRouteTitle : l10n.addRoute,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: l10n.routeNameField,
                  hintText: l10n.routeNameHint,
                ),
                textCapitalization: TextCapitalization.words,
                validator: _nameValidator,
              ),
              TextFormField(
                controller: _fromController,
                decoration: InputDecoration(
                  labelText: l10n.routeFromField,
                  hintText: l10n.routeFromHint,
                ),
                textCapitalization: TextCapitalization.words,
                validator: _fromValidator,
              ),
              TextFormField(
                controller: _toController,
                decoration: InputDecoration(
                  labelText: l10n.routeToField,
                  hintText: l10n.routeToHint,
                ),
                textCapitalization: TextCapitalization.words,
                validator: _toValidator,
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule),
                title: Text(l10n.departureTimeField),
                subtitle: Text(departureLabel),
                trailing: Icon(AppTheme.forwardChevron(context)),
                onTap: _pickDepartureTime,
              ),
              if (!widget.isEditing) ...[
                const SizedBox(height: 8),
                Text(l10n.newRouteHistoryNote),
              ],
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _save,
                child: Text(widget.isEditing ? l10n.saveChanges : l10n.add),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
