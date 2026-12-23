// Pictures of the profile, settings, backup and family group screens.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_s9a.dart';
import 'package:my_app/features/auth/data/auth_providers.dart';
import 'package:my_app/features/auth/domain/auth.dart';
import 'package:my_app/features/backup/presentation/backup_file_gateway.dart';
import 'package:my_app/features/budget/domain/budget_store.dart';
import 'package:my_app/features/family_group/data/data_scope.dart';
import 'package:my_app/features/family_group/data/group_providers.dart';
import 'package:my_app/features/family_group/data/in_memory_group_repository.dart';
import 'package:my_app/features/family_group/domain/family_group.dart';
import 'package:my_app/features/planner/domain/plan_store.dart';
import 'package:my_app/features/shopping/domain/checked_store.dart';

import 'shot_data.dart';
import 'shot_kit.dart';

class _Gateway implements BackupFileGateway {
  const _Gateway(this.text);

  final String text;

  @override
  bool get usesFiles => true;

  @override
  Future<bool?> export(String json, {required String fileName}) async => true;

  @override
  Future<String?> import() async => text;
}

class _Cloud implements GroupDataFactory {
  @override
  PlanStore plan(String groupId) => const BlockedPlanStore();

  @override
  BudgetStore budget(String groupId) => const BlockedBudgetStore();

  @override
  CheckedStore checked(String groupId) => const BlockedCheckedStore();
}

final _copy = jsonEncode({
  'format': 'orario-backup',
  'version': 1,
  'createdAt': '2026-10-01T10:00:00Z',
  'data': {
    'own_recipes_v1': '[{},{},{}]',
    'meal_plan_v1': '[{"date":"2026-10-01"},{"date":"2026-10-02"}]',
  },
});

const _signedIn =
    AuthUser(uid: 'me', displayName: 'Олена', email: 'olena@example.com');

final InMemoryGroupRepository _group = InMemoryGroupRepository();
bool _groupReady = false;

Future<void> _prepareGroup() async {
  if (_groupReady) return;
  _groupReady = true;
  await _group.createGroup('me');
  final adult = await _group.invite('me', GroupRole.member);
  await _group.acceptInvitation('u2', adult.id);
  await _group.setMyName('u2', 'Андрій');
  final child = await _group.invite('me', GroupRole.child);
  await _group.acceptInvitation('u3', child.id);
  await _group.setMyName('u3', 'Соломія');
  await _group.invite('me', GroupRole.guest);
}

List<Override> _backup(String text) =>
    [backupFileGatewayProvider.overrideWithValue(_Gateway(text))];

Future<void> _restore(WidgetTester tester, _) async {
  await tester.tap(find.text(SS9a.restoreFromFile));
  await settleShot(tester);
}

void main() {
  setUpAll(_prepareGroup);

  screenShot('s9a_profile_family', route: '/profile');
  screenShot('s9a_profile_bottom', route: '/profile', prepare: (tester, _) async {
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await settleShot(tester);
  });
  screenShot('s9a_profile_guest', route: '/profile', empty: true);
  screenShot('s9a_profile_signed_in', route: '/profile', overrides: [
    authUserProvider.overrideWith((ref) => Stream.value(_signedIn)),
  ], prepare: (tester, _) async {
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await settleShot(tester);
  });
  screenShot('s9a_profile_scale13', route: '/profile', textScale: 1.3);
  screenShot('s9a_settings', route: '/settings');
  screenShot('s9a_settings_scale20', route: '/settings', textScale: 2);
  screenShot('s9a_backup', route: '/backup', overrides: _backup(_copy));
  screenShot('s9a_backup_preview',
      route: '/backup', overrides: _backup(_copy), prepare: _restore);
  screenShot('s9a_backup_error',
      route: '/backup', overrides: _backup('привіт'), prepare: _restore);
  screenShot('s9a_group_closed', route: '/group');
  screenShot('s9a_group_members', route: '/group', overrides: [
    groupDataFactoryProvider.overrideWithValue(_Cloud()),
    authUserProvider.overrideWith((ref) => Stream.value(shotGroupOwner)),
    familyGroupRepositoryProvider.overrideWithValue(_group),
  ]);
}
