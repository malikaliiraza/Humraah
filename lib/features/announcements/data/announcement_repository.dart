import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/announcement.dart';

/// Persists the transport office's announcements on this device, so the
/// feed students read survives restarts with no account or backend.
///
/// The first run seeds exactly two clearly labelled sample announcements
/// — a sample delay alert for a sample route and a sample general notice
/// — so the feed is not empty before the office posts anything. A corrupt
/// stored entry is skipped, never a crash. There is no delivery to another
/// phone: announcements are posted and read on this phone, and sending
/// them to students' own phones is roadmap.
class AnnouncementRepository extends ChangeNotifier {
  AnnouncementRepository();

  static const String announcementsKey = 'saferide_announcements_v1';
  static const String readIdsKey = 'saferide_announcements_read_v1';

  List<Announcement> _announcements = <Announcement>[];

  /// Ids of announcements the student has opened, persisted separately
  /// so a re-install of the list never loses the read state.
  Set<String> _readIds = <String>{};

  /// All announcements, newest first, deduped by id: if the same
  /// announcement was ever stored twice, it shows once.
  List<Announcement> get announcements {
    final seen = <String>{};
    final sorted = <Announcement>[
      for (final item in _announcements)
        if (seen.add(item.id)) item,
    ];
    sorted.sort((a, b) => b.postedAt.compareTo(a.postedAt));
    return List.unmodifiable(sorted);
  }

  /// How many announcements the student has not opened yet.
  int get unreadCount {
    return announcements.where((item) => !_readIds.contains(item.id)).length;
  }

  /// Announcements the student has not opened yet, newest first.
  List<Announcement> get unreadAnnouncements {
    return announcements.where((item) => !_readIds.contains(item.id)).toList();
  }

  /// True when the student has opened the announcement with this id.
  bool isRead(String id) => _readIds.contains(id);

  /// Loads the stored announcements, seeding the two labelled samples on
  /// the very first run only. Call once at startup.
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(announcementsKey);
    if (raw == null) {
      _announcements = _seedSamples();
      _readIds = <String>{};
      await _persist();
      notifyListeners();
      return;
    }
    _announcements = _decodeList(raw);
    _readIds = prefs.getStringList(readIdsKey)?.toSet() ?? <String>{};
    notifyListeners();
  }

  /// The two first-run samples. Both titles carry "(Sample)" and the
  /// delay is tied to a sample route — no real route, bus or delay is
  /// ever invented here.
  List<Announcement> _seedSamples() {
    final now = DateTime.now();
    final delayId = nextId();
    var noticeId = nextId();
    if (noticeId == delayId) {
      final digits = (int.parse(delayId.substring(4)) + 1) % 1000000;
      noticeId = 'ANN-${digits.toString().padLeft(6, '0')}';
    }
    return <Announcement>[
      Announcement(
        id: delayId,
        title: 'Route A delay updates (Sample)',
        body: 'Delay estimates for Route A are shown on the Home and '
            'Routes pages, from the schedule and recent trips. This is a '
            'sample notice from the transport office.',
        kind: AnnouncementKind.delay,
        routeId: 'route-a',
        routeName: 'Route A',
        postedAt: now.subtract(const Duration(minutes: 32)),
      ),
      Announcement(
        id: noticeId,
        title: 'Semester bus passes are ready (Sample)',
        body: 'Students who paid the semester bus fee can collect their '
            'digital bus pass from the transport office counter.',
        kind: AnnouncementKind.general,
        postedAt: now.subtract(const Duration(hours: 3)),
      ),
    ];
  }

  /// A corrupt stored entry loads as an empty list, never a crash; a
  /// single bad announcement is dropped rather than wiping the whole list.
  List<Announcement> _decodeList(String? raw) {
    if (raw == null) return <Announcement>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <Announcement>[];
      final items = <Announcement>[];
      for (final entry in decoded) {
        try {
          if (entry is Map<String, dynamic>) {
            items.add(Announcement.fromJson(entry));
          }
        } catch (_) {
          // One bad announcement must not wipe the rest of the list.
        }
      }
      return items;
    } catch (_) {
      return <Announcement>[];
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      announcementsKey,
      jsonEncode(
        _announcements.map((item) => item.toJson()).toList(),
      ),
    );
    await prefs.setStringList(readIdsKey, _readIds.toList());
  }

  /// Next id for a new announcement, e.g. "ANN-483920": the prefix plus
  /// six digits from the current time, so ids are unique in practice.
  String nextId() {
    final millis = DateTime.now().millisecondsSinceEpoch % 1000000;
    return 'ANN-${millis.toString().padLeft(6, '0')}';
  }

  /// Posts a new announcement. The title and body must be non-empty
  /// after trimming, or an [ArgumentError] is thrown and nothing is
  /// stored. The new announcement starts unread.
  Future<Announcement> postAnnouncement({
    required String title,
    required String body,
    required AnnouncementKind kind,
    String? routeId,
    String? routeName,
  }) async {
    final cleanTitle = title.trim();
    final cleanBody = body.trim();
    if (cleanTitle.isEmpty) {
      throw ArgumentError('An announcement needs a title.');
    }
    if (cleanBody.isEmpty) {
      throw ArgumentError('An announcement needs a body.');
    }
    var id = nextId();
    while (_announcements.any((item) => item.id == id)) {
      final digits = (int.parse(id.substring(4)) + 1) % 1000000;
      id = 'ANN-${digits.toString().padLeft(6, '0')}';
    }
    final announcement = Announcement(
      id: id,
      title: cleanTitle,
      body: cleanBody,
      kind: kind,
      routeId: routeId,
      routeName: routeName,
      postedAt: DateTime.now(),
    );
    _announcements = <Announcement>[announcement, ..._announcements];
    await _persist();
    notifyListeners();
    return announcement;
  }

  /// Marks one announcement read. A no-op when the id is unknown or the
  /// announcement is already read.
  Future<void> markRead(String id) async {
    if (_readIds.contains(id)) return;
    if (_announcements.every((item) => item.id != id)) return;
    _readIds = <String>{..._readIds, id};
    await _persist();
    notifyListeners();
  }

  /// Marks every announcement read. A no-op when there is nothing unread.
  Future<void> markAllRead() async {
    if (unreadCount == 0) return;
    _readIds = _announcements.map((item) => item.id).toSet();
    await _persist();
    notifyListeners();
  }

  /// Removes an announcement, and forgets its read state too. A no-op
  /// when the id is unknown.
  Future<void> removeAnnouncement(String id) async {
    if (_announcements.every((item) => item.id != id)) return;
    _announcements = _announcements.where((item) => item.id != id).toList();
    _readIds = _readIds.where((readId) => readId != id).toSet();
    await _persist();
    notifyListeners();
  }
}
