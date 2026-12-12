import 'package:flutter/material.dart';

import '../models/university_profile.dart';

/// The university's header: a monogram avatar in the brand colour, the
/// university name and its tagline.
///
/// Shown at the top of the home screen and as the live preview on the
/// branding screen, so every university sees its own name where
/// students look first.
class UniversityHeader extends StatelessWidget {
  const UniversityHeader({required this.profile, super.key});

  final UniversityProfile profile;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          backgroundColor: profile.brandColor,
          child: Text(
            profile.monogram,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                profile.name,
                style: Theme.of(context).textTheme.titleMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                profile.tagline,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
