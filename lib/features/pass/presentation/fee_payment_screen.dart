import 'package:flutter/material.dart';

import '../../../core/app_localization.dart';
import '../../../core/page_container.dart';
import '../../../core/role_gate.dart';
import '../data/bus_pass_repository.dart';
import '../models/bus_pass.dart';
import '../../../core/back_button.dart';

/// Transport-office fee recording for an issued bus pass.
///
/// Only the office role may open this: students cannot record their own
/// fee as paid. On confirm the pass is saved as paid and valid for one
/// semester from today.
class FeePaymentScreen extends StatefulWidget {
  const FeePaymentScreen({required this.pass, super.key});

  final BusPass pass;

  @override
  State<FeePaymentScreen> createState() => _FeePaymentScreenState();
}

class _FeePaymentScreenState extends State<FeePaymentScreen> {
  final BusPassRepository _repository = const BusPassRepository();
  late final TextEditingController _amountController;
  String _method = BusPass.paymentMethods.first;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: widget.pass.feeAmountPkr.toString(),
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _confirmPayment() async {
    final amount = int.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = AppLocalizations.of(context).enterFeeAmount);
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });
    final paid = widget.pass.recordPayment(
      amount: amount,
      method: _method,
      paidAt: DateTime.now(),
    );
    await _repository.savePass(paid);
    if (!mounted) return;
    Navigator.of(context).pop(true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppLocalizations.of(context).feeRecordedUntil(paid.validUntilLabel),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final blocked = roleGateBlock(context,
        allowed: (role) => role.canUseOfficeTools, title: l10n.paySemesterFee);
    if (blocked != null) return blocked;
    return Scaffold(
      appBar: AppBar(
          leading: const HumrahBackButton(onDark: true),
          leadingWidth: 96,
          title: Text(l10n.paySemesterFee)),
      body: SingleChildScrollView(
        child: PageContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.pass.studentName,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        '${widget.pass.routeName} • ${widget.pass.semesterLabel}',
                      ),
                      const SizedBox(height: 8),
                      Text(l10n.paymentRecordsNote),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: l10n.amountPaid,
                  errorText: _error,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _method,
                decoration: InputDecoration(
                  labelText: l10n.paidViaField,
                  border: const OutlineInputBorder(),
                ),
                items: BusPass.paymentMethods
                    .map(
                      (method) => DropdownMenuItem<String>(
                        value: method,
                        child: Text(method),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _method = value);
                },
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _saving ? null : _confirmPayment,
                child: Text(l10n.recordFeeAsPaid),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
