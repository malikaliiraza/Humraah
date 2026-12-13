import 'package:flutter_test/flutter_test.dart';
import 'package:saferide_campus/features/routes/data/repositories/route_repository.dart';
import 'package:saferide_campus/features/workspace/workspace_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('production mode has zero demo data; demo shows samples', () async {
    final service = WorkspaceService();
    expect(await service.mode(), AppMode.demo);
    expect(WorkspaceService.demoDataVisible(AppMode.demo), isTrue);
    expect(WorkspaceService.demoDataVisible(AppMode.production), isFalse);
    // Production route list starts empty (main passes routes: []).
    expect(RouteRepository(routes: []).routes, isEmpty);
    expect(RouteRepository().routes, isNotEmpty);
  });

  test('first-run wizard creates workspace + owner, switches production',
      () async {
    final service = WorkspaceService();
    final workspace = await service.createWorkspace(
      name: 'Riphah International University',
      city: 'Sahiwal',
      campus: 'Sahiwal Campus',
      ownerEmail: 'admin@riphah.edu.pk',
    );
    expect(workspace.ownerEmail, 'admin@riphah.edu.pk');
    expect(
        workspace.universityId, startsWith('riphah-international-university-'));
    expect(await service.mode(), AppMode.production);
    expect((await service.workspace())?.universityId, workspace.universityId);
  });

  test('tenant scoping: uni A data invisible in uni B', () {
    final records = [
      (id: 't1', uni: 'uni-a'),
      (id: 't2', uni: 'uni-b'),
      (id: 't3', uni: 'uni-a'),
    ];
    final visible = WorkspaceService.scoped(records, 'uni-a', (r) => r.uni);
    expect(visible.map((r) => r.id), ['t1', 't3']);
  });

  test('parent link: correct links one parent, wrong/revoked rejected',
      () async {
    final service = ParentLinkService();
    final link = await service.codeForStudent('F24-BSSE-0068', 'uni-a');
    expect(link.code, startsWith('PAR-'));
    final wrong = await service.redeem('PAR-XXXX-XXXX', 'mom@mail.com');
    expect(wrong.error, ParentLinkError.notFound);
    final ok = await service.redeem(link.code, 'mom@mail.com');
    expect(ok.error, isNull);
    expect(await service.linkedStudentId('mom@mail.com'), 'F24-BSSE-0068');
    // Stranger cannot reuse the same code.
    final stranger = await service.redeem(link.code, 'stranger@mail.com');
    expect(stranger.error, ParentLinkError.alreadyLinked);
    // Revoke removes access immediately.
    await service.revoke(link.code);
    expect(await service.linkedStudentId('mom@mail.com'), isNull);
    final revoked = await service.redeem(link.code, 'mom@mail.com');
    expect(revoked.error, ParentLinkError.revoked);
  });

  test('regenerated parent code revokes the old one', () async {
    final service = ParentLinkService();
    final first = await service.codeForStudent('S1', 'uni-a');
    final second = await service.regenerate('S1', 'uni-a');
    expect(second.code, isNot(first.code));
    final old = await service.redeem(first.code, 'dad@mail.com');
    expect(old.error, ParentLinkError.revoked);
  });
}
