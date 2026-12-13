import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// Demo vs University/Production mode and tenant (workspace) model.
///
/// Demo mode is only for the owner checking the app: sample data,
/// clearly labelled, in a separate sample tenant. A sold university
/// deployment runs first-run setup, creates that university's
/// workspace, makes the first Google-signed-in admin the owner, and
/// switches to production where NO demo data is shown. Every record
/// carries a universityId; production isolation is enforced by
/// Firestore rules + server (README), this model shows/tests scoping.
enum AppMode { demo, production }

class UniversityWorkspace {
  const UniversityWorkspace({
    required this.universityId,
    required this.name,
    required this.city,
    required this.campus,
    required this.ownerEmail,
    this.brandColorKey = 'teal',
    this.isDemo = false,
  });

  final String universityId;
  final String name;
  final String city;
  final String campus;
  final String ownerEmail;
  final String brandColorKey;
  final bool isDemo;

  String get joinCode => universityId.toUpperCase();

  Map<String, dynamic> toJson() => <String, dynamic>{
        'universityId': universityId,
        'name': name,
        'city': city,
        'campus': campus,
        'ownerEmail': ownerEmail,
        'brandColorKey': brandColorKey,
        'isDemo': isDemo,
      };

  factory UniversityWorkspace.fromJson(Map<String, dynamic> json) {
    return UniversityWorkspace(
      universityId: json['universityId'] as String,
      name: json['name'] as String? ?? '',
      city: json['city'] as String? ?? '',
      campus: json['campus'] as String? ?? '',
      ownerEmail: json['ownerEmail'] as String? ?? '',
      brandColorKey: json['brandColorKey'] as String? ?? 'teal',
      isDemo: json['isDemo'] as bool? ?? false,
    );
  }

  static const UniversityWorkspace demo = UniversityWorkspace(
    universityId: 'demo-sample',
    name: 'Demo University (Sample)',
    city: 'Sahiwal',
    campus: 'Sample Campus',
    ownerEmail: '',
    isDemo: true,
  );
}

class WorkspaceService {
  WorkspaceService({SharedPreferences? prefs}) : _prefs = prefs;

  static const String _modeKey = 'humrah_app_mode_v1';
  static const String _workspaceKey = 'humrah_workspace_v1';
  final SharedPreferences? _prefs;

  Future<SharedPreferences> get _store async =>
      _prefs ?? await SharedPreferences.getInstance();

  Future<AppMode> mode() async {
    final prefs = await _store;
    return prefs.getString(_modeKey) == 'production'
        ? AppMode.production
        : AppMode.demo;
  }

  Future<UniversityWorkspace?> workspace() async {
    final prefs = await _store;
    final raw = prefs.getString(_workspaceKey);
    if (raw == null) return null;
    try {
      return UniversityWorkspace.fromJson(
          jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// First-run setup: creates the workspace, records the owner admin,
  /// switches to production (demo data gone/not shown).
  Future<UniversityWorkspace> createWorkspace({
    required String name,
    required String city,
    required String campus,
    required String ownerEmail,
    String brandColorKey = 'teal',
  }) async {
    final slug = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final random = Random.secure();
    const alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    final suffix =
        List.generate(4, (_) => alphabet[random.nextInt(alphabet.length)])
            .join()
            .toLowerCase();
    final workspace = UniversityWorkspace(
      universityId: '$slug-$suffix',
      name: name.trim(),
      city: city.trim(),
      campus: campus.trim(),
      ownerEmail: ownerEmail.trim(),
      brandColorKey: brandColorKey,
    );
    final prefs = await _store;
    await prefs.setString(_workspaceKey, jsonEncode(workspace.toJson()));
    await prefs.setString(_modeKey, 'production');
    return workspace;
  }

  static List<T> scoped<T>(
    List<T> records,
    String universityId,
    String Function(T record) universityIdOf,
  ) {
    return records.where((r) => universityIdOf(r) == universityId).toList();
  }

  static bool demoDataVisible(AppMode mode) => mode == AppMode.demo;
}

/// Parent linking code on a student's ticket/pass: links ONE parent
/// account to ONLY that student.
class ParentLink {
  const ParentLink({
    required this.code,
    required this.studentId,
    required this.universityId,
    this.linkedParentEmail,
    this.revoked = false,
  });
  final String code;
  final String studentId;
  final String universityId;
  final String? linkedParentEmail;
  final bool revoked;

  bool get isLinked => linkedParentEmail != null;

  ParentLink copyWith({String? linkedParentEmail, bool? revoked}) {
    return ParentLink(
      code: code,
      studentId: studentId,
      universityId: universityId,
      linkedParentEmail: linkedParentEmail ?? this.linkedParentEmail,
      revoked: revoked ?? this.revoked,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'code': code,
        'studentId': studentId,
        'universityId': universityId,
        'linkedParentEmail': linkedParentEmail,
        'revoked': revoked,
      };

  factory ParentLink.fromJson(Map<String, dynamic> json) {
    return ParentLink(
      code: json['code'] as String,
      studentId: json['studentId'] as String? ?? '',
      universityId: json['universityId'] as String? ?? '',
      linkedParentEmail: json['linkedParentEmail'] as String?,
      revoked: json['revoked'] as bool? ?? false,
    );
  }
}

enum ParentLinkError { notFound, revoked, alreadyLinked }

class ParentLinkService {
  ParentLinkService({SharedPreferences? prefs}) : _prefs = prefs;
  static const String _key = 'humrah_parent_links_v1';
  final SharedPreferences? _prefs;

  Future<SharedPreferences> get _store async =>
      _prefs ?? await SharedPreferences.getInstance();

  Future<List<ParentLink>> links() async {
    final prefs = await _store;
    final raw = prefs.getString(_key);
    if (raw == null) return <ParentLink>[];
    try {
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => ParentLink.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return <ParentLink>[];
    }
  }

  Future<void> _save(List<ParentLink> links) async {
    final prefs = await _store;
    await prefs.setString(
        _key, jsonEncode(links.map((l) => l.toJson()).toList()));
  }

  String _newCode() {
    final random = Random.secure();
    const alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    String group() =>
        List.generate(4, (_) => alphabet[random.nextInt(alphabet.length)])
            .join();
    return 'PAR-${group()}-${group()}';
  }

  Future<ParentLink> codeForStudent(
      String studentId, String universityId) async {
    final all = await links();
    // Stable per student across views/workspaces until regenerated:
    // match on student only, never mint a second code for a view.
    final existing =
        all.where((l) => l.studentId == studentId && !l.revoked).firstOrNull;
    if (existing != null) return existing;
    final link = ParentLink(
      code: _newCode(),
      studentId: studentId,
      universityId: universityId,
    );
    all.insert(0, link);
    await _save(all);
    return link;
  }

  /// Registers a ticket's fixed parent code so redeem can find it.
  Future<ParentLink> ensureCode(
      String code, String studentId, String universityId) async {
    final all = await links();
    final existing = all.where((l) => l.code == code).firstOrNull;
    if (existing != null) return existing;
    final link = ParentLink(
        code: code, studentId: studentId, universityId: universityId);
    await _save([link, ...all]);
    return link;
  }

  Future<ParentLink> regenerate(String studentId, String universityId) async {
    final all = await links();
    await _save([
      for (final l in all)
        if (l.studentId == studentId) l.copyWith(revoked: true) else l,
    ]);
    return codeForStudent(studentId, universityId);
  }

  Future<void> revoke(String code) async {
    final all = await links();
    await _save([
      for (final l in all) l.code == code ? l.copyWith(revoked: true) : l,
    ]);
  }

  Future<({ParentLink? link, ParentLinkError? error})> redeem(
      String code, String parentEmail) async {
    final normalized = code.trim().toUpperCase();
    final all = await links();
    final link = all.where((l) => l.code == normalized).firstOrNull;
    if (link == null) return (link: null, error: ParentLinkError.notFound);
    if (link.revoked) return (link: null, error: ParentLinkError.revoked);
    if (link.isLinked &&
        link.linkedParentEmail!.toLowerCase() !=
            parentEmail.trim().toLowerCase()) {
      return (link: null, error: ParentLinkError.alreadyLinked);
    }
    final linked = link.copyWith(linkedParentEmail: parentEmail.trim());
    await _save([
      for (final l in all) l.code == normalized ? linked : l,
    ]);
    return (link: linked, error: null);
  }

  Future<String?> linkedStudentId(String parentEmail) async {
    final all = await links();
    return all
        .where((l) =>
            !l.revoked &&
            l.linkedParentEmail?.toLowerCase() ==
                parentEmail.trim().toLowerCase())
        .firstOrNull
        ?.studentId;
  }
}
