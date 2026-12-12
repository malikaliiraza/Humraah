import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Centres page content with a maximum width on laptop/desktop, so the
/// app never stretches edge to edge on a wide screen. Narrow screens
/// use the full width with the standard 16px page padding.
class PageContainer extends StatelessWidget {
  const PageContainer({
    required this.child,
    this.maxWidth = 1100,
    this.padding = const EdgeInsets.all(AppTheme.spacing),
    this.alignment = Alignment.topCenter,
    super.key,
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}

/// A section heading: sentence case, hierarchy from size and colour.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {this.trailing, super.key});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}
