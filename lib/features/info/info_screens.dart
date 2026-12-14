import 'package:flutter/material.dart';

import '../../core/app_localization.dart';
import '../../core/humrah_logo.dart';
import '../../core/page_container.dart';
import '../../core/back_button.dart';

/// Plain information pages: About ہمراہ, Safety and privacy, Help and
/// FAQ, Contact Transport Office. No invented pricing or claims.
class InfoScreen extends StatelessWidget {
  const InfoScreen({required this.kind, super.key});

  final InfoKind kind;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (title, sections) = switch (kind) {
      InfoKind.about => (
          l10n.aboutHumrah,
          <(String?, String)>[
            (null, l10n.aboutBody),
            (l10n.aboutBenefitsTitle, l10n.aboutBenefit1),
            (null, l10n.aboutBenefit2),
            (null, l10n.aboutBenefit3),
            (null, l10n.aboutBenefit4),
            (l10n.pilotTitle, l10n.pilotBody),
          ],
        ),
      InfoKind.safety => (
          l10n.safetyPrivacy,
          <(String?, String)>[
            (l10n.safetyPrivacy, l10n.safetyBody),
            (null, l10n.privacyBody),
          ],
        ),
      InfoKind.help => (
          l10n.helpFaq,
          <(String?, String)>[
            (l10n.faqQ1, l10n.faqA1),
            (l10n.faqQ2, l10n.faqA2),
            (l10n.faqQ3, l10n.faqA3),
            (l10n.faqQ4, l10n.faqA4),
          ],
        ),
      InfoKind.contact => (
          l10n.contactOffice,
          <(String?, String)>[
            (null, l10n.contactBody),
            (l10n.contactHoursTitle, l10n.contactHoursBody),
            (null, l10n.contactDetailsNote),
          ],
        ),
    };
    return Scaffold(
      appBar: AppBar(
          leading: const HumrahBackButton(onDark: true),
          leadingWidth: 96,
          title: Text(title)),
      body: SingleChildScrollView(
        child: PageContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: HumrahLogo(size: 128)),
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < sections.length; i++) ...[
                        if (i > 0) const Divider(height: 32),
                        if (sections[i].$1 != null) ...[
                          Text(sections[i].$1!,
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                        ],
                        Text(sections[i].$2,
                            style: Theme.of(context).textTheme.bodyLarge),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: Text(l10n.versionLabel,
                    style: Theme.of(context).textTheme.bodySmall),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum InfoKind { about, safety, help, contact }
