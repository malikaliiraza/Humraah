import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../../core/app_localization.dart';
import '../../../core/app_theme.dart';
import '../../../core/role_gate.dart';
import '../../../core/page_container.dart';
import '../data/ticket_repository.dart';
import '../../auth/auth_service.dart';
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

  Future<void> _checkCode(String code) async {
    if (_validating || code.trim().isEmpty || code == _lastCode) return;
    setState(() {
      _validating = true;
      _lastCode = code;
      _passResult = null;
      _tripResult = null;
    });
    if (TripTicket.looksLikeTripTicket(code)) {
      final auth = context.read<AuthService>();
      var tickets = await _tripRepo.tickets();
      if (tickets.isEmpty) tickets = [TripTicket.sample()];
      var result = TripTicketValidator().validate(code, tickets);
      // A used ticket scanned again creates a duplicate-scan alert.
      if (result.status == TripTicketValidation.alreadyUsed &&
          result.ticket != null) {
        await _tripRepo.recordDuplicateScan(
          result.ticket!,
          auth.displayName ?? auth.email ?? auth.role?.name ?? 'teacher',
        );
      }
      if (!mounted) return;
      setState(() {
        _tripResult = result;
        _result = null;
        _passResult = null;
        _matched = null;
        _validating = false;
      });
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
  }

  void _scanAnother() {
    setState(() {
      _lastCode = null;
      _result = null;
      _passResult = null;
      _tripResult = null;
      _matched = null;
      _manualController.clear();
    });
  }

  @override
  void dispose() {
    _manualController.dispose();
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
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _manualController,
                      onSubmitted: (value) => _checkCode(value),
                      decoration: InputDecoration(
                        labelText: l10n.enterCodeManually,
                        hintText: l10n.ticketCodeHint,
                        helperText: l10n.ticketCode,
                        filled: true,
                        fillColor: Colors.white,
                        border: const OutlineInputBorder(
                          borderSide: BorderSide(
                              color: AppTheme.primaryTeal, width: 1.2),
                        ),
                        enabledBorder: const OutlineInputBorder(
                          borderSide: BorderSide(
                              color: AppTheme.primaryTeal, width: 1.2),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _validating
                        ? null
                        : () => _checkCode(_manualController.text),
                    child: Text(l10n.check),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_validating) const Center(child: CircularProgressIndicator()),
              if ((_result != null ||
                      _passResult != null ||
                      _tripResult != null) &&
                  !_validating)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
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
                          if (_tripResult!.status ==
                              TripTicketValidation.valid) ...[
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: () async {
                                      final auth = context.read<AuthService>();
                                      final messenger =
                                          ScaffoldMessenger.of(context);
                                      await _tripRepo.verifyBoarding(
                                        _tripResult!.ticket!.ticketId,
                                        auth.displayName ??
                                            auth.email ??
                                            auth.role?.name ??
                                            'teacher',
                                      );
                                      if (!mounted) return;
                                      messenger.showSnackBar(
                                        SnackBar(
                                            content: Text(l10n.ticketVerified)),
                                      );
                                      _scanAnother();
                                    },
                                    child: Text(l10n.ticketVerifyBoarding),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  onPressed: () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                          content: Text(l10n.ticketDenied)),
                                    );
                                    _scanAnother();
                                  },
                                  child: Text(l10n.ticketDeny),
                                ),
                              ],
                            ),
                          ],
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
            ],
          )),
    );
  }
}
