import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_localization.dart';
import '../../core/page_container.dart';
import '../auth/auth_service.dart';
import 'workspace_service.dart';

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
  String _colorKey = 'teal';
  String? _error;
  UniversityWorkspace? _created;

  @override
  void dispose() {
    _nameController.dispose();
    _cityController.dispose();
    _campusController.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final l10n = AppLocalizations.of(context);
    final auth = context.read<AuthService>();
    if (_nameController.text.trim().isEmpty ||
        _cityController.text.trim().isEmpty ||
        _campusController.text.trim().isEmpty) {
      setState(() => _error = l10n.setupFillAll);
      return;
    }
    final workspace = await WorkspaceService().createWorkspace(
      name: _nameController.text,
      city: _cityController.text,
      campus: _campusController.text,
      ownerEmail: auth.email ?? '',
      brandColorKey: _colorKey,
    );
    if (!mounted) return;
    setState(() {
      _created = workspace;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final created = _created;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.setupTitle)),
      body: SingleChildScrollView(
        child: PageContainer(
          maxWidth: 640,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.setupBody),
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
              else ...[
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
              ],
            ],
          ),
        ),
      ),
    );
  }
}
