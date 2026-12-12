import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/app_localization.dart';
import '../../../core/app_theme.dart';
import '../../../core/role_gate.dart';
import '../../../core/page_container.dart';
import '../data/ticket_repository.dart';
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
  IssuedTicket? _matched;
  bool _validating = false;

  Future<void> _checkCode(String code) async {
    if (_validating || code.trim().isEmpty || code == _lastCode) return;
    setState(() {
      _validating = true;
      _lastCode = code;
    });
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
    return switch (_result) {
      TicketValidation.valid => AppTheme.onTimeGreen,
      TicketValidation.alreadyUsed => AppTheme.alertAmber,
      TicketValidation.unknownCode => AppTheme.dangerRed,
      TicketValidation.badFormat => AppTheme.dangerRed,
      null => AppTheme.primaryTeal,
    };
  }

  String _resultText(AppLocalizations l10n) {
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
        allowed: (role) => role.canUseDriverTools, title: l10n.scanTicket);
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
              if (_result != null && !_validating)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _lastCode ?? '',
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
