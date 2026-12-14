import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_localization.dart';
import '../../../core/app_theme.dart';
import '../../../core/page_container.dart';
import '../data/announcement_repository.dart';
import '../models/announcement.dart';
import '../../../core/back_button.dart';

/// The announcements feed: what the transport office has posted — delay
/// alerts, route changes and general notices — newest first.
///
/// Tapping an announcement marks it read and expands its full text;
/// tapping again collapses it. Unread announcements show a bold title
/// with an amber dot. Deleting asks first. When there is nothing to show,
/// the screen says so honestly instead of inventing a notice.
class AnnouncementsScreen extends StatefulWidget {
  const AnnouncementsScreen({super.key});

  @override
  State<AnnouncementsScreen> createState() => _AnnouncementsScreenState();
}

class _AnnouncementsScreenState extends State<AnnouncementsScreen> {
  /// Ids of announcements whose full body is expanded right now.
  final Set<String> _expandedIds = <String>{};

  @override
  void initState() {
    super.initState();
    // Opening Announcements clears the unread badge and dots.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AnnouncementRepository>().markAllRead();
    });
  }

  Future<void> _toggleExpanded(Announcement announcement) async {
    await context.read<AnnouncementRepository>().markRead(announcement.id);
    if (!mounted) return;
    setState(() {
      if (_expandedIds.contains(announcement.id)) {
        _expandedIds.remove(announcement.id);
      } else {
        _expandedIds.add(announcement.id);
      }
    });
  }

  Future<void> _confirmDelete(Announcement announcement) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteAnnouncementTitle),
        content: Text(l10n.cannotUndo),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await context
          .read<AnnouncementRepository>()
          .removeAnnouncement(announcement.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repository = context.watch<AnnouncementRepository>();
    final announcements = repository.announcements;
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: const HumrahBackButton(onDark: true),
        leadingWidth: 96,
        title: Text(l10n.announcements),
        actions: [
          if (repository.unreadCount > 0)
            TextButton(
              onPressed: () => repository.markAllRead(),
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              child: Text(l10n.markAllRead),
            ),
        ],
      ),
      body: announcements.isEmpty
          ? PageContainer(
              child: Center(
                child: Text(
                  l10n.noAnnouncementsFeed,
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : PageContainer(
              child: ListView.builder(
                padding: EdgeInsets.zero,
                itemCount: announcements.length,
                itemBuilder: (context, index) {
                  final announcement = announcements[index];
                  final unread = !repository.isRead(announcement.id);
                  final expanded = _expandedIds.contains(announcement.id);
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: InkWell(
                      onTap: () => _toggleExpanded(announcement),
                      borderRadius: BorderRadius.circular(AppTheme.radius),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                _KindChip(kind: announcement.kind),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    announcement.title,
                                    style: TextStyle(
                                      fontWeight: unread
                                          ? FontWeight.w600
                                          : FontWeight.normal,
                                    ),
                                  ),
                                ),
                                if (unread)
                                  const Icon(
                                    Icons.circle,
                                    size: 8,
                                    color: AppTheme.alertAmber,
                                  ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  tooltip: 'Delete ${announcement.title}',
                                  onPressed: () => _confirmDelete(announcement),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              announcement.body,
                              maxLines: expanded ? null : 2,
                              overflow: expanded
                                  ? TextOverflow.visible
                                  : TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                if (announcement.routeName != null) ...[
                                  const Icon(Icons.route),
                                  const SizedBox(width: 8),
                                  Text(announcement.routeName!),
                                  const SizedBox(width: 12),
                                ],
                                Text(
                                  l10n.relativeLabel(announcement.postedAt),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}

class _KindChip extends StatelessWidget {
  const _KindChip({required this.kind});

  final AnnouncementKind kind;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: kind.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppTheme.tagRadius),
      ),
      child: Text(
        kind.label,
        style: TextStyle(
          color: kind.color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
