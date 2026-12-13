import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/app_localization.dart';
import '../../../core/app_theme.dart';
import '../../../core/page_container.dart';
import '../../auth/auth_service.dart';
import '../../branding/data/university_profile_repository.dart';
import '../../routes/data/models/bus_route.dart';
import '../../routes/data/repositories/route_repository.dart';
import '../data/bus_pass_repository.dart';
import '../data/pass_sync_service.dart';
import '../domain/pass_qr.dart';
import '../models/bus_pass.dart';
import 'fee_payment_screen.dart';

/// Bus pass screen with an office-issued trust model.
///
/// Students, parents, drivers and guests can only VIEW a pass that the
/// transport office issued; with no pass they see the issued-by-office
/// explanation and a labelled SAMPLE preview whose QR the scanner
/// rejects. Only the Transport office role sees the issue form (after
/// fee verification) and can revoke the pass on this device.
class DigitalPassScreen extends StatefulWidget {
  const DigitalPassScreen({super.key});

  @override
  State<DigitalPassScreen> createState() => _DigitalPassScreenState();
}

class _DigitalPassScreenState extends State<DigitalPassScreen> {
  final BusPassRepository _repository = const BusPassRepository();
  final PassSyncService _sync = const PassSyncService();
  BusPass? _pass;
  bool _loading = true;
  bool _issuing = false;

  final _nameController = TextEditingController();
  final _idController = TextEditingController();
  final _semesterController = TextEditingController(
    text: BusPass.defaultSemesterLabel(DateTime.now()),
  );
  final _feeController = TextEditingController();
  final _receiptController = TextEditingController();
  String? _selectedRouteId;
  bool _feePaid = true;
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
    _receiptController.dispose();
    super.dispose();
  }

  UserRole get _role {
    try {
      return context.watch<AuthService>().role ?? UserRole.student;
    } on ProviderNotFoundException {
      // No session provided: safest default is the student view.
      return UserRole.student;
    }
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

  Future<void> _issuePass() async {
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
    setState(() {
      _issuing = true;
      _error = null;
    });
    final auth = context.read<AuthService>();
    try {
      var pass = await _repository.issuePass(
        role: _role,
        studentName: name,
        studentId: studentId,
        route: route,
        semesterLabel: semester,
        feeAmountPkr: fee,
        feePaid: _feePaid,
        receiptNo: _receiptController.text,
        sampleOnly: !auth.canDoRealOfficeActions,
      );
      final synced = auth.canDoRealOfficeActions && await _sync.syncPass(pass);
      pass = pass.copyWith(
        syncStatus:
            synced ? 'synced' : (_sync.canSync ? 'syncFailed' : 'local'),
      );
      await _repository.savePass(pass);
      if (!mounted) return;
      setState(() {
        _pass = pass;
        _issuing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.passIssuedSnack(pass.serial))),
      );
    } on StateError {
      if (!mounted) return;
      setState(() {
        _issuing = false;
        _error = l10n.passIssuedByOffice;
      });
    }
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

  Future<void> _revokePass() async {
    final pass = _pass;
    if (pass == null) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.revokePassTitle),
        content: Text(l10n.revokePassBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.keepIt),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.revokePass),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _sync.syncRevoked(pass);
    await _repository.clearPass();
    if (!mounted) return;
    setState(() => _pass = null);
  }

  Color _statusColor(BusPass pass) {
    if (pass.isSample || !pass.isOfficeIssued) return AppTheme.dangerRed;
    if (pass.isActive) return AppTheme.onTimeGreen;
    if (pass.isExpired) return AppTheme.dangerRed;
    return AppTheme.alertAmber;
  }

  @override
  Widget build(BuildContext context) {
    final routes = context.watch<RouteRepository>().routes;
    final l10n = AppLocalizations.of(context);
    final isOffice = _role == UserRole.office;
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.myBusPass)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final pass = _pass;
    return Scaffold(
      appBar: AppBar(
        title: Text(isOffice ? l10n.issuePassTitle : l10n.myBusPass),
      ),
      body: SingleChildScrollView(
        child: PageContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (pass != null) ...[
                _PassCard(
                  pass: pass,
                  statusColor: _statusColor(pass),
                  // Fee recording and revoking are office actions only.
                  onPayFee: isOffice && !pass.isActive ? _openPayment : null,
                  onRevoke: isOffice ? _revokePass : null,
                ),
                const SizedBox(height: 24),
              ],
              if (isOffice)
                _IssueForm(
                  nameController: _nameController,
                  idController: _idController,
                  semesterController: _semesterController,
                  feeController: _feeController,
                  receiptController: _receiptController,
                  routes: routes,
                  selectedRouteId: _selectedRouteId,
                  onRouteChanged: (value) {
                    setState(() => _selectedRouteId = value);
                  },
                  feePaid: _feePaid,
                  onFeePaidChanged: (value) {
                    setState(() => _feePaid = value);
                  },
                  error: _error,
                  issuing: _issuing,
                  onIssue: _issuePass,
                )
              else if (pass == null) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.badge_outlined,
                            color: AppTheme.primaryTeal),
                        const SizedBox(width: 12),
                        Expanded(child: Text(l10n.passIssuedByOffice)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.passSamplePreview,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                _PassCard(
                  pass: BusPass.sample(),
                  statusColor: _statusColor(BusPass.sample()),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _IssueForm extends StatelessWidget {
  const _IssueForm({
    required this.nameController,
    required this.idController,
    required this.semesterController,
    required this.feeController,
    required this.receiptController,
    required this.routes,
    required this.selectedRouteId,
    required this.onRouteChanged,
    required this.feePaid,
    required this.onFeePaidChanged,
    required this.error,
    required this.issuing,
    required this.onIssue,
  });

  final TextEditingController nameController;
  final TextEditingController idController;
  final TextEditingController semesterController;
  final TextEditingController feeController;
  final TextEditingController receiptController;
  final List<BusRoute> routes;
  final String? selectedRouteId;
  final ValueChanged<String?> onRouteChanged;
  final bool feePaid;
  final ValueChanged<bool> onFeePaidChanged;
  final String? error;
  final bool issuing;
  final VoidCallback onIssue;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.issuePassIntro),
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
        const SizedBox(height: 12),
        TextField(
          controller: receiptController,
          decoration: InputDecoration(
            labelText: l10n.receiptNoField,
            border: const OutlineInputBorder(),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.feePaidToggle),
          value: feePaid,
          onChanged: onFeePaidChanged,
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          Text(error!, style: const TextStyle(color: AppTheme.dangerRed)),
        ],
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: issuing ? null : onIssue,
          child: Text(l10n.issuePassButton),
        ),
      ],
    );
  }
}

class _PassCard extends StatelessWidget {
  const _PassCard({
    required this.pass,
    required this.statusColor,
    this.onPayFee,
    this.onRevoke,
  });

  final BusPass pass;
  final Color statusColor;
  final VoidCallback? onPayFee;
  final VoidCallback? onRevoke;

  String _syncLabel(AppLocalizations l10n) {
    return switch (pass.syncStatus) {
      'synced' => l10n.passSyncSynced,
      'syncFailed' => l10n.passSyncFailed,
      _ => l10n.passSyncLocal,
    };
  }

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
                Stack(
                  alignment: Alignment.center,
                  children: [
                    QrImageView(
                      data: PassQr.encode(pass),
                      version: QrVersions.auto,
                      size: 220,
                      backgroundColor: Colors.white,
                    ),
                    if (pass.isSample)
                      Transform.rotate(
                        angle: -0.5,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: AppTheme.dangerRed,
                              width: 3,
                            ),
                            borderRadius: BorderRadius.circular(4),
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                          child: Text(
                            l10n.passSampleWatermark,
                            style: const TextStyle(
                              color: AppTheme.dangerRed,
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2,
                            ),
                          ),
                        ),
                      ),
                  ],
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
                  pass.isSample
                      ? l10n.passSamplePreview
                      : l10n.showCodeConductor,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (!pass.isSample && !pass.isOfficeIssued) ...[
          Text(
            l10n.passLegacyNote,
            style: const TextStyle(color: AppTheme.dangerRed),
          ),
          const SizedBox(height: 12),
        ],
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
        if (pass.isOfficeIssued) ...[
          _PassRow(
            label: l10n.passRowIssuedBy,
            value: l10n.transportOfficeIssuer,
          ),
          if (pass.receiptNo != null)
            _PassRow(label: l10n.passRowReceipt, value: pass.receiptNo!),
          _PassRow(label: l10n.passRowSync, value: _syncLabel(l10n)),
        ],
        if (onPayFee != null) ...[
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: onPayFee,
            child: Text(
              pass.isExpired ? l10n.renewPayFee : l10n.paySemesterFee,
            ),
          ),
        ],
        if (onRevoke != null) ...[
          const SizedBox(height: 12),
          TextButton(onPressed: onRevoke, child: Text(l10n.revokePass)),
        ],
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
