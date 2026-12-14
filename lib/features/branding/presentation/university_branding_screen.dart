import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_localization.dart';
import '../../../core/page_container.dart';
import '../data/university_profile_repository.dart';
import '../models/university_profile.dart';
import 'university_header.dart';
import '../../../core/back_button.dart';

/// The transport office edits its university branding here: the name,
/// the tagline and one of five brand colours.
///
/// The preview at the top updates live as the office types or picks a
/// colour, so it sees exactly what students will see on the home
/// screen, the admin dashboard and the bus pass. Saving stores the
/// profile on this device; Reset restores the Riphah default.
class UniversityBrandingScreen extends StatefulWidget {
  const UniversityBrandingScreen({super.key});

  @override
  State<UniversityBrandingScreen> createState() =>
      _UniversityBrandingScreenState();
}

class _UniversityBrandingScreenState extends State<UniversityBrandingScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _taglineController;
  late String _selectedColorKey;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    final profile = context.read<UniversityProfileRepository>().profile;
    _nameController = TextEditingController(text: profile.name);
    _taglineController = TextEditingController(text: profile.tagline);
    _selectedColorKey = profile.brandColorKey;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _taglineController.dispose();
    super.dispose();
  }

  /// The profile as the preview shows it: what is typed so far, falling
  /// back to the saved profile while a field is blank.
  UniversityProfile get _previewProfile {
    final saved = context.read<UniversityProfileRepository>().profile;
    final name = _nameController.text.trim();
    final tagline = _taglineController.text.trim();
    return UniversityProfile(
      name: name.isEmpty ? saved.name : name,
      tagline: tagline.isEmpty ? saved.tagline : tagline,
      brandColorKey: _selectedColorKey,
    );
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final error = UniversityProfile.validateName(name);
    if (error != null) {
      setState(() => _nameError = error);
      return;
    }
    final profile = UniversityProfile(
      name: name,
      tagline: _taglineController.text.trim(),
      brandColorKey: _selectedColorKey,
    );
    await context.read<UniversityProfileRepository>().saveProfile(profile);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).brandingSaved),
      ),
    );
  }

  Future<void> _reset() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.resetBrandingTitle),
        content: Text(l10n.resetBrandingBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.keepIt),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.reset),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final repository = context.read<UniversityProfileRepository>();
    await repository.resetToDefault();
    const profile = UniversityProfile.defaultProfile;
    setState(() {
      _nameController.text = profile.name;
      _taglineController.text = profile.tagline;
      _selectedColorKey = profile.brandColorKey;
      _nameError = null;
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).brandingReset),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
          leading: const HumrahBackButton(onDark: true),
          leadingWidth: 96,
          title: Text(l10n.universityBranding)),
      body: PageContainer(
          padding: EdgeInsets.zero,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: UniversityHeader(profile: _previewProfile),
                ),
              ),
              const SizedBox(height: 16),
              Text(l10n.brandingIntro),
              const SizedBox(height: 16),
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: l10n.universityName,
                  border: const OutlineInputBorder(),
                  errorText: _nameError,
                ),
                onChanged: (_) {
                  if (_nameError != null) setState(() => _nameError = null);
                  setState(() {});
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _taglineController,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: l10n.taglineHint,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.brandColour,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in UniversityProfile.brandColors.entries)
                    ChoiceChip(
                      label: Text(l10n.brandColorName(entry.key)),
                      selected: _selectedColorKey == entry.key,
                      selectedColor: entry.value,
                      labelStyle: TextStyle(
                        color: _selectedColorKey == entry.key
                            ? Colors.white
                            : null,
                        fontWeight: _selectedColorKey == entry.key
                            ? FontWeight.w600
                            : FontWeight.normal,
                      ),
                      avatar: _selectedColorKey == entry.key
                          ? const Icon(Icons.check,
                              size: 20, color: Colors.white)
                          : null,
                      onSelected: (selected) {
                        if (!selected) return;
                        setState(() => _selectedColorKey = entry.key);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _save,
                child: Text(l10n.saveBranding),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _reset,
                child: Text(l10n.resetToDefault),
              ),
            ],
          )),
    );
  }
}
