import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_localization.dart';
import '../../core/page_container.dart';
import '../auth/auth_service.dart';
import 'workspace_service.dart';
import '../../core/back_button.dart';

/// First-run university onboarding.
///
/// A sold deployment starts clean: create the university workspace,
/// the signed-in admin becomes owner, branding is set, then routes
/// and invites follow. Switching to production removes demo data
/// from view. Each university is a separate tenant.
class SetupWizardScreen extends StatefulWidget {
  const SetupWizardScreen({super.key});

  @override
  State<SetupWizardScreen> createState() => _SetupWizardScreenState();
}

class _SetupWizardScreenState extends State<SetupWizardScreen> {
  final _nameController = TextEditingController();
  final _cityController = TextEditingController();
  final _campusController = TextEditingController();
  final _adminNameController = TextEditingController();
  final _adminEmailController = TextEditingController();
  String _colorKey = 'teal';
  String? _error;
  int _step = 0;
  UniversityWorkspace? _created;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthService>();
    _adminNameController.text = auth.displayName ?? '';
    _adminEmailController.text = auth.email ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _cityController.dispose();
    _campusController.dispose();
    _adminNameController.dispose();
    _adminEmailController.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final l10n = AppLocalizations.of(context);
    final auth = context.read<AuthService>();
    if (_nameController.text.trim().isEmpty ||
        _cityController.text.trim().isEmpty ||
        _campusController.text.trim().isEmpty ||
        _adminNameController.text.trim().isEmpty ||
        !_adminEmailController.text.trim().contains('@')) {
      setState(() => _error = l10n.setupFillAll);
      return;
    }
    final workspace = await WorkspaceService().createWorkspace(
      name: _nameController.text,
      city: _cityController.text,
      campus: _campusController.text,
      ownerEmail: _adminEmailController.text.trim().isNotEmpty
          ? _adminEmailController.text.trim()
          : (auth.email ?? ''),
      brandColorKey: _colorKey,
    );
    if (!mounted) return;
    setState(() {
      _created = workspace;
      _error = null;
    });
    // The creator is the first Admin: office portion opens scoped
    // to this workspace, where trips and codes are managed.
    await auth.becomeWorkspaceAdmin(workspace.universityId);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final created = _created;
    return Scaffold(
      appBar: AppBar(
          leading: HumrahBackButton(
            onDark: true,
            preferOnBack: _step == 1,
            onBack: _step == 1 ? () => setState(() => _step = 0) : null,
          ),
          leadingWidth: 96,
          title: Text(l10n.setupTitle)),
      body: SingleChildScrollView(
        child: PageContainer(
          maxWidth: 640,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.setupBody),
              const SizedBox(height: 8),
              Text(
                _step == 0 ? l10n.setupStepUniversity : l10n.setupStepAdmin,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              if (created != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      l10n.setupCreated(created.name, created.joinCode),
                    ),
                  ),
                )
              else if (_step == 0) ...[
                TextField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: l10n.setupUniversityName,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _cityController,
                  decoration: InputDecoration(
                    labelText: l10n.setupCity,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _campusController,
                  decoration: InputDecoration(
                    labelText: l10n.setupCampus,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () {
                    if (_nameController.text.trim().isEmpty ||
                        _cityController.text.trim().isEmpty ||
                        _campusController.text.trim().isEmpty) {
                      setState(() => _error = l10n.setupFillAll);
                    } else {
                      setState(() {
                        _error = null;
                        _step = 1;
                      });
                    }
                  },
                  child: Text(l10n.setupNext),
                ),
              ] else ...[
                Text(l10n.setupAdminNote),
                const SizedBox(height: 12),
                TextField(
                  controller: _adminNameController,
                  decoration: InputDecoration(
                    labelText: l10n.setupAdminName,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _adminEmailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: l10n.setupAdminEmail,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _colorKey,
                  decoration: InputDecoration(
                    labelText: l10n.setupBrandColour,
                    border: const OutlineInputBorder(),
                  ),
                  items: [
                    for (final key in ['teal', 'navy', 'green', 'maroon'])
                      DropdownMenuItem(
                        value: key,
                        child: Text(l10n.brandColorName(key)),
                      ),
                  ],
                  onChanged: (v) => setState(() => _colorKey = v ?? 'teal'),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                ],
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _create,
                  child: Text(l10n.setupCreateButton),
                ),
                TextButton(
                  onPressed: () => setState(() => _step = 0),
                  child: Text(l10n.setupBack),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
