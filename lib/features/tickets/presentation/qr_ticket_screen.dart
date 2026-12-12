import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/app_localization.dart';
import '../../../core/app_theme.dart';
import '../../../core/page_container.dart';
import '../../auth/auth_service.dart';
import '../data/models/campus_ticket.dart';

/// Shows one offline ticket as a QR code.
///
/// The QR encodes only the ticket code — no personal data — and the screen
/// works with no network, which is the point on routes where signal drops.
class QrTicketScreen extends StatelessWidget {
  const QrTicketScreen({required this.ticket, super.key});

  final CampusTicket ticket;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    var isGuest = true;
    try {
      isGuest = context.watch<AuthService>().isGuest;
    } on ProviderNotFoundException {
      isGuest = true;
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.myTicket)),
      body: SingleChildScrollView(
        child: PageContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isGuest) ...[
                Card(
                  color: AppTheme.amberBright.withValues(alpha: 0.14),
                  child: ListTile(
                    leading: const Icon(Icons.info_outline,
                        color: AppTheme.alertAmber),
                    title: Text(l10n.sampleTicket,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(l10n.sampleTicketNote),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      QrImageView(
                        data: ticket.code,
                        version: QrVersions.auto,
                        size: 220,
                        backgroundColor: Colors.white,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        ticket.code,
                        style: Theme.of(context).textTheme.titleMedium,
                        textAlign: TextAlign.center,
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
              _TicketRow(label: l10n.passRowRoute, value: ticket.routeName),
              _TicketRow(
                label: l10n.ticketRowJourney,
                valueWidget: Row(
                  children: [
                    Flexible(child: Text(ticket.from)),
                    const SizedBox(width: 8),
                    Icon(
                      Directionality.of(context) == TextDirection.rtl
                          ? Icons.arrow_back
                          : Icons.arrow_forward,
                      size: 18,
                      color: AppTheme.primaryTeal,
                    ),
                    const SizedBox(width: 8),
                    Flexible(child: Text(ticket.to)),
                  ],
                ),
              ),
              _TicketRow(label: l10n.ticketRowDate, value: ticket.dateLabel),
              _TicketRow(label: l10n.ticketRowSeat, value: ticket.seat),
            ],
          ),
        ),
      ),
    );
  }
}

class _TicketRow extends StatelessWidget {
  const _TicketRow({required this.label, this.value, this.valueWidget});

  final String label;
  final String? value;
  final Widget? valueWidget;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          Expanded(
            child: valueWidget ??
                Text(value ?? '', style: Theme.of(context).textTheme.bodyLarge),
          ),
        ],
      ),
    );
  }
}
