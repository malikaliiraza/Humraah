import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_localization.dart';
import '../../core/app_theme.dart';
import '../../core/page_container.dart';
import '../../core/role_gate.dart';
import 'auth_service.dart';
import 'invite_service.dart';

/// Admin-only verification codes screen.
///
/// The whole verification-code procedure lives inside Admin: create,
/// list (active/used/expired), copy/share, revoke and regenerate.
/// Student/Parent/Teacher/Driver never manage codes; they only enter
/// a code on the verification screen to open their portion.
class InvitesScreen extends StatelessWidget {
  const InvitesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final blocked = roleGateBlock(context,
        allowed: (role) => role.canUseOfficeTools,
        title: l10n.adminVerificationCodes);
    if (blocked != null) return blocked;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.adminVerificationCodes)),
      body: const SingleChildScrollView(
        child: PageContainer(child: VerificationCodesSection()),
      ),
    );
  }
}

/// Complete Admin verification-codes procedure, embedded in the Admin
/// dashboard and opened full-screen from there / the Demo guide.
class VerificationCodesSection extends StatefulWidget {
  const VerificationCodesSection({super.key});

  @override
  State<VerificationCodesSection> createState() =>
      _VerificationCodesSectionState();
}

class _VerificationCodesSectionState extends State<VerificationCodesSection> {
  final InviteService _service = InviteService();
  final _identifierController = TextEditingController();
  UserRole _role = UserRole.student;
  int _expiryDays = InviteCode.validDays;
  String _filter = 'all';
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

  List<InviteCode> get _visible => switch (_filter) {
        'active' => _invites.where((i) => i.isActive).toList(),
        'used' => _invites.where((i) => i.isUsed).toList(),
        'expired' => _invites
            .where((i) => !i.isUsed && !i.revoked && !i.isActive)
            .toList(),
        _ => _invites,
      };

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
      expiryDays: _expiryDays,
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

  Future<void> _copy(InviteCode invite) async {
    await Clipboard.setData(ClipboardData(text: invite.code));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).inviteCodeCopied)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    AuthService? auth;
    try {
      auth = context.watch<AuthService>();
    } on ProviderNotFoundException {
      auth = null; // single-screen tests; real app always provides it
    }
    final demo = !(auth?.canDoRealOfficeActions ?? false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.adminVerificationCodes,
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(l10n.adminVerificationCodesBody),
        const SizedBox(height: 12),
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
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          initialValue: _expiryDays,
          decoration: InputDecoration(
            labelText: l10n.inviteExpiryField,
            border: const OutlineInputBorder(),
          ),
          items: [
            for (final days in const [1, 7, 30])
              DropdownMenuItem(
                value: days,
                child: Text(l10n.inviteExpiryDays(days)),
              ),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _expiryDays = value);
          },
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: const TextStyle(color: AppTheme.dangerRed)),
        ],
        const SizedBox(height: 16),
        ElevatedButton.icon(
          key: const Key('adminCreateInviteButton'),
          onPressed: () => _create(demo),
          style:
              ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          icon: const Icon(Icons.key_outlined),
          label: Text(l10n.inviteCreateButton),
        ),
        const SizedBox(height: 24),
        Text(l10n.invitesListTitle,
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final (key, label) in <(String, String)>[
              ('all', l10n.inviteFilterAll),
              ('active', l10n.inviteFilterActive),
              ('used', l10n.inviteFilterUsed),
              ('expired', l10n.inviteFilterExpired),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _filter == key,
                onSelected: (_) => setState(() => _filter = key),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_visible.isEmpty)
          Text(l10n.invitesEmpty)
        else
          for (final invite in _visible)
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
                  )} · '
                  '${l10n.inviteCreatedOn(
                    AppLocalizations.current.dateLabel(invite.createdAt),
                  )}'
                  '${invite.isUsed ? '\n${l10n.inviteRedeemedBy(invite.redeemedBy ?? '', AppLocalizations.current.dateLabel(invite.redeemedAt ?? invite.createdAt))}' : ''}',
                ),
                isThreeLine: true,
                trailing: Wrap(
                  spacing: 0,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.copy_outlined),
                      tooltip: l10n.inviteCopyCode,
                      onPressed: () => _copy(invite),
                    ),
                    IconButton(
                      icon: const Icon(Icons.share_outlined),
                      tooltip: l10n.inviteShare,
                      onPressed: () => _share(invite),
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh_outlined),
                      tooltip: l10n.inviteRegenerate,
                      onPressed: () async {
                        await _service.regenerateInvite(invite,
                            expiryDays: _expiryDays);
                        await _load();
                      },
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
    );
  }
}
