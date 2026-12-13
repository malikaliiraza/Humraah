import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../../core/app_localization.dart';
import '../../../core/app_theme.dart';
import '../../../core/role_gate.dart';
import '../../../core/page_container.dart';
import '../data/ticket_repository.dart';
import '../../auth/auth_service.dart';
import '../../attendance/data/attendance_repository.dart';
import '../../attendance/models/boarding_record.dart';
import '../../pass/domain/pass_qr.dart';
import '../data/trip_ticket_repository.dart';
import '../domain/trip_ticket.dart';
import '../domain/ticket_validator.dart';

/// Conductor mode: scan a student's QR ticket and check it.
///
/// The camera reads the code; if the camera is unavailable (no permission,
/// web without a camera) the code can be typed in by hand. The code is
/// checked against the tickets issued on this device — a valid ticket is
/// marked used so it cannot be scanned twice. Cross-device checks need a
/// shared backend and are roadmap.
class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key});

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  final TicketRepository _tickets = const TicketRepository();
  final TicketValidator _validator = TicketValidator();
  final TextEditingController _manualController = TextEditingController();

  String? _lastCode;
  TicketValidation? _result;
  PassScanResult? _passResult;
  TripTicketScan? _tripResult;
  final TripTicketRepository _tripRepo = const TripTicketRepository();
  IssuedTicket? _matched;
  bool _validating = false;
  TripTicket? _verifiedTicket;
  List<DuplicateScanAlert> _duplicateAlerts = <DuplicateScanAlert>[];
  DateTime? _lastCheckAt;
  final ScrollController _scroll = ScrollController();
  final GlobalKey _resultKey = GlobalKey();

  void _scrollToResult() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _resultKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx,
            duration: const Duration(milliseconds: 350), alignment: 0.05);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _loadAlerts();
  }

  Future<void> _loadAlerts() async {
    final alerts = await _tripRepo.alerts();
    if (mounted) setState(() => _duplicateAlerts = alerts);
  }

  Future<void> _checkCode(String code) async {
    if (_validating || code.trim().isEmpty) return;
    // Camera repeats within 3s are ignored; a deliberate re-scan after
    // that (same code) MUST run so duplicate use is caught.
    final now = DateTime.now();
    if (code == _lastCode &&
        _lastCheckAt != null &&
        now.difference(_lastCheckAt!) < const Duration(seconds: 3)) {
      return;
    }
    _lastCheckAt = now;
    setState(() {
      _validating = true;
      _lastCode = code;
      _passResult = null;
      _tripResult = null;
      _verifiedTicket = null;
    });
    if (TripTicket.looksLikeTripTicket(code)) {
      final auth = context.read<AuthService>();
      final attendance = context.read<AttendanceRepository>();
      await _tripRepo.ensureDemoTicket();
      var tickets = await _tripRepo.tickets();
      var result = TripTicketValidator()
          .validate(code, tickets, allowSample: auth.isDemo);
      // A used ticket scanned again creates a duplicate-scan alert.
      if ((result.status == TripTicketValidation.alreadyUsed ||
              (result.status == TripTicketValidation.expiredScreenshot &&
                  (result.ticket?.isUsed ?? false))) &&
          result.ticket != null) {
        await _tripRepo.recordDuplicateScan(
          result.ticket!,
          auth.displayName ?? auth.email ?? auth.role?.name ?? 'teacher',
        );
        await _loadAlerts();
      }
      // ONE tap on Verify completes boarding: a valid ticket is consumed
      // immediately (no second preview button below the fold).
      TripTicket? verified;
      if (result.status == TripTicketValidation.valid &&
          result.ticket != null) {
        verified = await _tripRepo.verifyBoarding(
          result.ticket!.ticketId,
          auth.displayName ?? auth.email ?? auth.role?.name ?? 'teacher',
        );
        await attendance.markBoarded(BoardingRecord(
          id: attendance.nextId(),
          studentId: verified.studentId,
          studentName: verified.studentName,
          routeId: verified.routeId,
          boardedAt: DateTime.now(),
          method: 'scan',
        ));
        result = TripTicketScan(TripTicketValidation.valid, ticket: verified);
      }
      if (!mounted) return;
      setState(() {
        _tripResult = result;
        _verifiedTicket = verified;
        _result = null;
        _passResult = null;
        _matched = null;
        _validating = false;
      });
      _scrollToResult();
      return;
    }
    if (PassQr.looksLikePass(code)) {
      final passResult = PassValidator().validate(code);
      if (!mounted) return;
      setState(() {
        _passResult = passResult;
        _result = null;
        _matched = null;
        _validating = false;
      });
      _scrollToResult();
      return;
    }
    final issued = await _tickets.issuedTickets();
    final result = _validator.validate(code, issued);
    final matched = _validator.find(code, issued);
    if (result == TicketValidation.valid) {
      await _tickets.markUsed(code.trim());
    }
    if (!mounted) return;
    setState(() {
      _result = result;
      _matched = matched;
      _validating = false;
    });
    _scrollToResult();
  }

  void _scanAnother() {
    setState(() {
      _lastCode = null;
      _result = null;
      _passResult = null;
      _tripResult = null;
      _verifiedTicket = null;
      _matched = null;
      _manualController.clear();
    });
  }

  @override
  void dispose() {
    _manualController.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Color _resultColor() {
    if (_tripResult != null) {
      return _tripResult!.status == TripTicketValidation.valid
          ? AppTheme.onTimeGreen
          : AppTheme.dangerRed;
    }
    if (_passResult != null) {
      return _passResult!.isValid ? AppTheme.onTimeGreen : AppTheme.dangerRed;
    }
    return switch (_result) {
      TicketValidation.valid => AppTheme.onTimeGreen,
      TicketValidation.alreadyUsed => AppTheme.alertAmber,
      TicketValidation.unknownCode => AppTheme.dangerRed,
      TicketValidation.badFormat => AppTheme.dangerRed,
      null => AppTheme.primaryTeal,
    };
  }

  String _resultText(AppLocalizations l10n) {
    final trip = _tripResult;
    if (trip != null) {
      final ticket = trip.ticket;
      return switch (trip.status) {
        TripTicketValidation.valid => l10n.scanTicketValid,
        TripTicketValidation.expiredScreenshot =>
          l10n.scanTicketExpiredScreenshot,
        TripTicketValidation.alreadyUsed => l10n.scanTicketAlreadyUsed(
            ticket?.verifiedBy ?? '—',
            ticket?.verifiedAt == null
                ? '—'
                : AppLocalizations.current.dateLabel(ticket!.verifiedAt!),
          ),
        TripTicketValidation.sample => l10n.scanTicketSample,
        TripTicketValidation.tampered => l10n.scanPassTampered,
        TripTicketValidation.cancelled => l10n.ticketUsed,
        TripTicketValidation.unknownTicket => l10n.unknownCode,
        TripTicketValidation.badFormat => l10n.badFormat,
      };
    }
    final pass = _passResult;
    if (pass != null) {
      return switch (pass.status) {
        PassValidation.valid => l10n.scanPassValid(
            pass.studentName ?? '',
            pass.routeName ?? '',
            pass.expiry == null
                ? '—'
                : AppLocalizations.current.dateLabel(pass.expiry!),
          ),
        PassValidation.sample => l10n.scanPassSample,
        PassValidation.tampered => l10n.scanPassTampered,
        PassValidation.expired => l10n.scanPassExpired(
            pass.expiry == null
                ? '—'
                : AppLocalizations.current.dateLabel(pass.expiry!),
          ),
        PassValidation.notOfficeIssued => l10n.scanPassNotIssued,
        PassValidation.badFormat => l10n.badFormat,
      };
    }
    return switch (_result) {
      TicketValidation.valid => l10n.validTicket(
          _matched?.routeName ?? '',
          _matched?.seat ?? '',
        ),
      TicketValidation.alreadyUsed => l10n.alreadyUsed,
      TicketValidation.unknownCode => l10n.unknownCode,
      TicketValidation.badFormat => l10n.badFormat,
      null => '',
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final blocked = roleGateBlock(context,
        allowed: (role) => role.canScanTickets, title: l10n.scanTicket);
    if (blocked != null) return blocked;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.scanTicket)),
      body: PageContainer(
          padding: EdgeInsets.zero,
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.all(AppTheme.spacing),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppTheme.radius),
                child: SizedBox(
                  height: 280,
                  child: MobileScanner(
                    onDetect: (capture) {
                      final code = capture.barcodes.firstOrNull?.rawValue;
                      if (code != null) _checkCode(code);
                    },
                    errorBuilder: (context, error) {
                      return ColoredBox(
                        color: Colors.black12,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              l10n.cameraUnavailableTicket,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(l10n.pointCameraTicket),
              const SizedBox(height: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _manualController,
                    onSubmitted: (value) => _checkCode(value),
                    decoration: InputDecoration(
                      labelText: l10n.enterCodeManually,
                      hintText: l10n.ticketCodeHint,
                      helperText: l10n.ticketCode,
                      filled: true,
                      fillColor: Colors.white,
                      border: const OutlineInputBorder(
                        borderSide:
                            BorderSide(color: AppTheme.primaryTeal, width: 1.2),
                      ),
                      enabledBorder: const OutlineInputBorder(
                        borderSide:
                            BorderSide(color: AppTheme.primaryTeal, width: 1.2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: _validating
                        ? null
                        : () => _checkCode(_manualController.text),
                    style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52)),
                    child: Text(l10n.ticketVerifyBoarding),
                  ),
                  if (context.read<AuthService>().isDemo) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () async {
                        final ticket = await _tripRepo.ensureDemoTicket();
                        setState(() {
                          _manualController.text =
                              ticket.qrPayload(DateTime.now());
                          _lastCode = null;
                        });
                      },
                      child: Text(l10n.demoUseTicketCode),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final attendance = context.read<AttendanceRepository>();
                        await _tripRepo.resetDemoTicket();
                        await attendance.unmarkBoarded(
                            'SAMPLE-ID', 'route-b', DateTime.now());
                        if (!mounted) return;
                        _scanAnother();
                        await _loadAlerts();
                        messenger.showSnackBar(
                            SnackBar(content: Text(l10n.demoTicketResetDone)));
                      },
                      icon: const Icon(Icons.restart_alt),
                      label: Text(l10n.demoResetTicket),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              if (_validating) const Center(child: CircularProgressIndicator()),
              if ((_result != null ||
                      _passResult != null ||
                      _tripResult != null) &&
                  !_validating)
                Card(
                  key: _resultKey,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_verifiedTicket != null) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppTheme.onTimeGreen,
                              borderRadius:
                                  BorderRadius.circular(AppTheme.radius),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _verifiedTicket!.isSample
                                      ? l10n.verifiedSampleBanner
                                      : l10n.verifiedBanner,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  l10n.studentsBoardedToday(context
                                      .watch<AttendanceRepository>()
                                      .boardedTodayCount()),
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        Text(
                          _tripResult?.ticket?.ticketId ??
                              _passResult?.passId ??
                              _lastCode ??
                              '',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _resultText(l10n),
                          style: TextStyle(
                            color: _resultColor(),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (_matched != null) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Flexible(child: Text(_matched!.from)),
                              const SizedBox(width: 8),
                              Icon(
                                Directionality.of(context) == TextDirection.rtl
                                    ? Icons.arrow_back
                                    : Icons.arrow_forward,
                                size: 18,
                                color: AppTheme.primaryTeal,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                  child: Text(
                                      '${_matched!.to} · ${_matched!.dateLabel}')),
                            ],
                          ),
                        ],
                        if (_tripResult?.ticket != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            '${_tripResult!.ticket!.studentName} · '
                            '${_tripResult!.ticket!.studentId}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '${_tripResult!.ticket!.routeName} · '
                            '${_tripResult!.ticket!.from} → '
                            '${_tripResult!.ticket!.to} · '
                            '${AppLocalizations.current.dateLabel(_tripResult!.ticket!.tripAt)}',
                          ),
                          Text(
                            _tripResult!.ticket!.paymentPaid
                                ? l10n.ticketPaymentPaid(
                                    _tripResult!.ticket!.paymentAmountPkr)
                                : l10n.scanTicketUnpaidWarning(
                                    _tripResult!.ticket!.paymentAmountPkr),
                            style: TextStyle(
                              color: _tripResult!.ticket!.paymentPaid
                                  ? AppTheme.onTimeGreen
                                  : AppTheme.dangerRed,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: _scanAnother,
                          child: Text(l10n.scanAnother),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_duplicateAlerts.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(l10n.duplicateAlertsTitle,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                for (final alert in _duplicateAlerts)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.warning_amber,
                          color: AppTheme.dangerRed),
                      title: Text(l10n.scanTicketDuplicateAlert(
                        alert.studentName,
                        alert.studentId,
                        AppLocalizations.current.dateLabel(alert.scannedAt),
                      )),
                      subtitle: Text(alert.ticketId),
                    ),
                  ),
              ],
            ],
          )),
    );
  }
}
