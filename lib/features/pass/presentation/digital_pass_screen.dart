import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/app_localization.dart';
import '../../../core/app_theme.dart';
import '../../../core/page_container.dart';
import '../../branding/data/university_profile_repository.dart';
import '../../routes/data/models/bus_route.dart';
import '../../routes/data/repositories/route_repository.dart';
import '../data/bus_pass_repository.dart';
import '../models/bus_pass.dart';
import 'fee_payment_screen.dart';

/// The student's digital bus pass: setup form when there is no pass yet,
/// then a pass card with a QR code of the pass serial.
///
/// The pass is stored only on this phone. The fee amount starts at the
/// sample fee and the student edits it to what their university charges —
/// the screen says so, because no real university fee is bundled.
class DigitalPassScreen extends StatefulWidget {
  const DigitalPassScreen({super.key});

  @override
  State<DigitalPassScreen> createState() => _DigitalPassScreenState();
}

class _DigitalPassScreenState extends State<DigitalPassScreen> {
  final BusPassRepository _repository = const BusPassRepository();
  BusPass? _pass;
  bool _loading = true;

  final _nameController = TextEditingController();
  final _idController = TextEditingController();
  final _semesterController = TextEditingController(
    text: BusPass.defaultSemesterLabel(DateTime.now()),
  );
  final _feeController = TextEditingController(
    text: BusPass.sampleFeePkr.toString(),
  );
  String? _selectedRouteId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPass();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _idController.dispose();
    _semesterController.dispose();
    _feeController.dispose();
    super.dispose();
  }

  Future<void> _loadPass() async {
    final pass = await _repository.loadPass();
    if (mounted) {
      setState(() {
        _pass = pass;
        _loading = false;
      });
    }
  }

  Future<void> _createPass() async {
    final name = _nameController.text.trim();
    final studentId = _idController.text.trim();
    final semester = _semesterController.text.trim();
    final fee = int.tryParse(_feeController.text.trim());
    final routes = context.read<RouteRepository>().routes;
    final route = routes.where((r) => r.id == _selectedRouteId).firstOrNull;
    final l10n = AppLocalizations.of(context);
    if (name.isEmpty || studentId.isEmpty || semester.isEmpty) {
      setState(() => _error = l10n.fillNameIdSemester);
      return;
    }
    if (fee == null || fee <= 0) {
      setState(() => _error = l10n.enterSemesterFee);
      return;
    }
    if (route == null) {
      setState(() => _error = l10n.pickYourRoute);
      return;
    }
    final pass = BusPass(
      serial: _repository.nextSerial(),
      studentName: name,
      studentId: studentId,
      routeId: route.id,
      routeName: route.name,
      semesterLabel: semester,
      feeAmountPkr: fee,
    );
    await _repository.savePass(pass);
    setState(() {
      _pass = pass;
      _error = null;
    });
  }

  Future<void> _openPayment() async {
    final pass = _pass;
    if (pass == null) return;
    final paid = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => FeePaymentScreen(pass: pass),
      ),
    );
    if (paid == true) await _loadPass();
  }

  Future<void> _removePass() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.removeBusPassTitle),
        content: Text(l10n.removeBusPassBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.keepIt),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.remove),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _repository.clearPass();
    if (!mounted) return;
    setState(() => _pass = null);
  }

  Color _statusColor(BusPass pass) {
    if (pass.isActive) return AppTheme.onTimeGreen;
    if (pass.isExpired) return AppTheme.dangerRed;
    return AppTheme.alertAmber;
  }

  @override
  Widget build(BuildContext context) {
    final routes = context.watch<RouteRepository>().routes;
    final l10n = AppLocalizations.of(context);
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.myBusPass)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final pass = _pass;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.myBusPass)),
      body: SingleChildScrollView(
        child: PageContainer(
          child: pass == null
              ? _SetupForm(
                  nameController: _nameController,
                  idController: _idController,
                  semesterController: _semesterController,
                  feeController: _feeController,
                  routes: routes,
                  selectedRouteId: _selectedRouteId,
                  onRouteChanged: (value) {
                    setState(() => _selectedRouteId = value);
                  },
                  error: _error,
                  onCreate: _createPass,
                )
              : _PassCard(
                  pass: pass,
                  statusColor: _statusColor(pass),
                  onPayFee: _openPayment,
                  onRemove: _removePass,
                ),
        ),
      ),
    );
  }
}

class _SetupForm extends StatelessWidget {
  const _SetupForm({
    required this.nameController,
    required this.idController,
    required this.semesterController,
    required this.feeController,
    required this.routes,
    required this.selectedRouteId,
    required this.onRouteChanged,
    required this.error,
    required this.onCreate,
  });

  final TextEditingController nameController;
  final TextEditingController idController;
  final TextEditingController semesterController;
  final TextEditingController feeController;
  final List<BusRoute> routes;
  final String? selectedRouteId;
  final ValueChanged<String?> onRouteChanged;
  final String? error;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.setupPassIntro),
        const SizedBox(height: 16),
        TextField(
          controller: nameController,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: l10n.fullName,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: idController,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: l10n.studentIdHint,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: selectedRouteId,
          decoration: InputDecoration(
            labelText: l10n.busRouteField,
            border: const OutlineInputBorder(),
          ),
          items: routes
              .map(
                (route) => DropdownMenuItem<String>(
                  value: route.id,
                  child: Text('${route.name} — ${route.from} to ${route.to}'),
                ),
              )
              .toList(),
          onChanged: onRouteChanged,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: semesterController,
          decoration: InputDecoration(
            labelText: l10n.semesterField,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: feeController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: l10n.semesterFeeField,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        Text(l10n.feeStartsSample),
        if (error != null) ...[
          const SizedBox(height: 12),
          Text(error!, style: const TextStyle(color: AppTheme.dangerRed)),
        ],
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: onCreate,
          child: Text(l10n.createMyBusPass),
        ),
      ],
    );
  }
}

class _PassCard extends StatelessWidget {
  const _PassCard({
    required this.pass,
    required this.statusColor,
    required this.onPayFee,
    required this.onRemove,
  });

  final BusPass pass;
  final Color statusColor;
  final VoidCallback onPayFee;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final universityProfile =
        context.watch<UniversityProfileRepository>().profile;
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Text(
                  universityProfile.name,
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                QrImageView(
                  data: pass.serial,
                  version: QrVersions.auto,
                  size: 220,
                  backgroundColor: Colors.white,
                ),
                const SizedBox(height: 16),
                Text(
                  pass.serial,
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppTheme.tagRadius),
                  ),
                  child: Text(
                    pass.statusLabel,
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.showCodeConductor,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        _PassRow(label: l10n.passRowStudent, value: pass.studentName),
        _PassRow(label: l10n.passRowStudentId, value: pass.studentId),
        _PassRow(label: l10n.passRowRoute, value: pass.routeName),
        _PassRow(label: l10n.passRowSemester, value: pass.semesterLabel),
        _PassRow(
          label: l10n.passRowSemesterFee,
          value: l10n.feeAmount(pass.feeAmountPkr),
        ),
        _PassRow(
          label: l10n.passRowFee,
          value: pass.feePaid
              ? l10n.feePaidVia(pass.paidVia ?? '—', pass.paidAtLabel)
              : l10n.feeUnpaid,
        ),
        _PassRow(label: l10n.passRowValid, value: pass.validRangeLabel),
        if (pass.isActive)
          _PassRow(
            label: l10n.passRowDaysLeft,
            value: '${pass.daysLeft}',
          ),
        const SizedBox(height: 24),
        if (!pass.isActive)
          ElevatedButton(
            onPressed: onPayFee,
            child: Text(
              pass.isExpired ? l10n.renewPayFee : l10n.paySemesterFee,
            ),
          ),
        if (!pass.isActive) const SizedBox(height: 12),
        TextButton(onPressed: onRemove, child: Text(l10n.removePass)),
      ],
    );
  }
}

class _PassRow extends StatelessWidget {
  const _PassRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 104,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          Expanded(
            child: Text(value, style: Theme.of(context).textTheme.bodyLarge),
          ),
        ],
      ),
    );
  }
}
