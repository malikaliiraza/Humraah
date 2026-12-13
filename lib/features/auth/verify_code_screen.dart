import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_localization.dart';
import '../../core/app_theme.dart';
import '../../core/humrah_logo.dart';
import '../../core/page_container.dart';
import 'auth_service.dart';
import 'invite_service.dart';

/// Verification gate after Google sign-in.
///
/// The real portion of Humrah opens only with a single-use code the
/// transport office issued to this person's student ID or email.
/// Wrong, expired or used codes stay locked here.
class VerifyCodeScreen extends StatefulWidget {
  const VerifyCodeScreen({super.key});

  @override
  State<VerifyCodeScreen> createState() => _VerifyCodeScreenState();
}

class _VerifyCodeScreenState extends State<VerifyCodeScreen> {
  final _codeController = TextEditingController();
  final _idController = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _codeController.dispose();
    _idController.dispose();
    super.dispose();
  }

  String _errorText(AppLocalizations l10n, RedeemError error) {
    return switch (error) {
      RedeemError.notFound => l10n.verifyErrorNotFound,
      RedeemError.expired => l10n.verifyErrorExpired,
      RedeemError.alreadyUsed => l10n.verifyErrorUsed,
      RedeemError.revoked => l10n.verifyErrorRevoked,
      RedeemError.mismatch => l10n.verifyErrorMismatch,
      RedeemError.offline => l10n.verifyErrorOffline,
    };
  }

  Future<void> _redeem() async {
    final l10n = AppLocalizations.of(context);
    if (_codeController.text.trim().isEmpty ||
        _idController.text.trim().isEmpty) {
      setState(() => _error = l10n.verifyFillBoth);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = context.read<AuthService>();
    final result = auth.isGuest
        ? await InviteService()
            .redeemDemo(_codeController.text, _idController.text)
        : await auth.redeemInvite(_codeController.text, _idController.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = result.ok ? null : _errorText(l10n, result.error!);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = context.watch<AuthService>();
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: PageContainer(
            maxWidth: 560,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: HumrahLogo(size: 120, showTagline: false)),
                const SizedBox(height: 24),
                Text(
                  l10n.verifyTitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(l10n.verifyBody, textAlign: TextAlign.center),
                if (auth.email != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    auth.email!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
                const SizedBox(height: 24),
                TextField(
                  controller: _codeController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: l10n.verifyCodeField,
                    hintText: 'HUM-XXXX-XXXX',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _idController,
                  decoration: InputDecoration(
                    labelText: l10n.verifyIdField,
                    border: const OutlineInputBorder(),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!,
                      style: const TextStyle(color: AppTheme.dangerRed)),
                ],
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _busy ? null : _redeem,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: Text(l10n.verifyButton),
                ),
                const SizedBox(height: 12),
                Text(l10n.verifyBootstrapNote,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => context.read<AuthService>().backToRoles(),
                  child: Text(l10n.verifyBackToRoles),
                ),
                TextButton(
                  onPressed: () => context.read<AuthService>().signOut(),
                  child: Text(l10n.signOut),
                ),
                TextButton(
                  onPressed: () =>
                      context.read<AuthService>().continueAsGuest(),
                  child: Text(l10n.verifyDemoInstead),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
