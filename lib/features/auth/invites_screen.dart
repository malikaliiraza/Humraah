import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_localization.dart';
import '../../core/app_theme.dart';
import '../../core/page_container.dart';
import 'auth_service.dart';
import 'invite_service.dart';

/// Transport office verification invites.
///
/// Verified office creates real single-use codes (Firestore
/// `invites/{code}`). Demo office creates clearly labelled demo codes
/// stored locally. Codes are shared as a WhatsApp-ready message.
class InvitesScreen extends StatefulWidget {
  const InvitesScreen({super.key});

  @override
  State<InvitesScreen> createState() => _InvitesScreenState();
}

class _InvitesScreenState extends State<InvitesScreen> {
  final InviteService _service = InviteService();
  final _identifierController = TextEditingController();
  UserRole _role = UserRole.student;
  List<InviteCode> _invites = <InviteCode>[];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _identifierController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final invites = await _service.localInvites();
    if (mounted) {
      setState(() {
        _invites = invites;
        _loading = false;
      });
    }
  }

  String _roleLabel(AppLocalizations l10n, UserRole role) {
    return switch (role) {
      UserRole.student => l10n.roleStudent,
      UserRole.parent => l10n.roleParent,
      UserRole.driver => l10n.roleDriver,
      UserRole.teacher => l10n.roleTeacher,
      UserRole.office => l10n.roleOffice,
    };
  }

  String _statusLabel(AppLocalizations l10n, InviteCode invite) {
    return switch (invite.statusKey) {
      'revoked' => l10n.inviteStatusRevoked,
      'redeemed' => l10n.inviteStatusRedeemed,
      'expired' => l10n.inviteStatusExpired,
      _ => l10n.inviteStatusActive,
    };
  }

  Future<void> _create(bool demo) async {
    final l10n = AppLocalizations.of(context);
    final identifier = _identifierController.text.trim();
    if (identifier.isEmpty) {
      setState(() => _error = l10n.inviteFillIdentifier);
      return;
    }
    final invite = await _service.createInvite(
      role: _role,
      identifier: identifier,
      demo: demo,
    );
    _identifierController.clear();
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.inviteCreated(invite.code))),
    );
  }

  Future<void> _share(InviteCode invite) async {
    final urdu = context.read<LanguageService>().language == AppLanguage.urdu;
    final message = invite.shareMessage(urdu: urdu);
    try {
      await SharePlus.instance.share(ShareParams(text: message));
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: message));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).inviteCopied)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = context.watch<AuthService>();
    final demo = !auth.canDoRealOfficeActions;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.invitesTitle)),
      body: SingleChildScrollView(
        child: PageContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (demo)
                Card(
                  color: AppTheme.amberBright.withValues(alpha: 0.18),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(l10n.invitesDemoNote),
                  ),
                ),
              const SizedBox(height: 16),
              Text(l10n.invitesIntro),
              const SizedBox(height: 16),
              DropdownButtonFormField<UserRole>(
                initialValue: _role,
                decoration: InputDecoration(
                  labelText: l10n.inviteRoleField,
                  border: const OutlineInputBorder(),
                ),
                items: [
                  for (final role in UserRole.values)
                    DropdownMenuItem(
                      value: role,
                      child: Text(_roleLabel(l10n, role)),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _role = value);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _identifierController,
                decoration: InputDecoration(
                  labelText: l10n.inviteIdentifierField,
                  border: const OutlineInputBorder(),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!,
                    style: const TextStyle(color: AppTheme.dangerRed)),
              ],
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => _create(demo),
                icon: const Icon(Icons.key_outlined),
                label: Text(l10n.inviteCreateButton),
              ),
              const SizedBox(height: 24),
              Text(l10n.invitesListTitle,
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else if (_invites.isEmpty)
                Text(l10n.invitesEmpty)
              else
                for (final invite in _invites)
                  Card(
                    child: ListTile(
                      title: Text(
                        '${invite.code}${invite.isDemo ? ' · ${l10n.demoLabel}' : ''}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${_roleLabel(l10n, invite.role)} · '
                        '${invite.identifier}\n'
                        '${_statusLabel(l10n, invite)} · '
                        '${l10n.inviteExpires(
                          AppLocalizations.current.dateLabel(invite.expiresAt),
                        )}',
                      ),
                      isThreeLine: true,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.share_outlined),
                            tooltip: l10n.inviteShare,
                            onPressed: () => _share(invite),
                          ),
                          if (invite.isActive)
                            IconButton(
                              icon: const Icon(Icons.block_outlined),
                              tooltip: l10n.inviteRevoke,
                              onPressed: () async {
                                await _service.revokeInvite(invite.code);
                                await _load();
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
