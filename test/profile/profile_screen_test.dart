import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s9a.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/features/auth/data/auth_providers.dart';
import 'package:my_app/features/auth/domain/auth.dart';
import 'package:my_app/features/backup/presentation/backup_screen.dart';
import 'package:my_app/features/family/data/family_providers.dart';
import 'package:my_app/features/family/domain/family.dart';
import 'package:my_app/features/family_group/presentation/group_screen.dart';
import 'package:my_app/features/auth/presentation/account_screen.dart';
import 'package:my_app/features/preferences/data/preferences_providers.dart';
import 'package:my_app/features/preferences/domain/food_preferences.dart';
import 'package:my_app/features/preferences/presentation/food_labels.dart';
import 'package:my_app/features/profile/presentation/account_page.dart';
import 'package:my_app/features/profile/presentation/profile_screen.dart';
import 'package:my_app/features/profile/presentation/settings_row.dart';
import 'package:my_app/features/profile/presentation/table_card.dart';
import 'package:my_app/features/recipes/presentation/cover/empty_plate.dart';
import 'package:my_app/features/settings/presentation/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _BrokenFamily extends FamilyNotifier {
  @override
  Future<List<FamilyMember>> build() async => throw StateError('broken');
}

Future<void> _pump(
  WidgetTester tester,
  Widget screen, {
  Flavor flavor = Flavor.prod,
  List<Override> overrides = const [],
  AuthUser? user,
  bool ownAuth = false,
}) async {
  await tester.pumpWidget(ProviderScope(
    retry: (_, _) => null,
    overrides: [
      appConfigProvider.overrideWithValue(AppConfig(flavor: flavor)),
      if (!ownAuth) authUserProvider.overrideWith((ref) => Stream<AuthUser?>.value(user)),
      ...overrides,
    ],
    child: MaterialApp(theme: AppTheme.light(), home: screen),
  ));
  await tester.pumpAndSettle();
}

String _family(int adults, int children) => encodeFamily([
      for (var i = 0; i < adults; i++) FamilyMember.of('a$i', MemberType.adult),
      for (var i = 0; i < children; i++) FamilyMember.of('c$i', MemberType.child),
    ]);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('people are counted with Ukrainian plurals', () {
    expect(SS9a.adults(1), '1 дорослий');
    expect(SS9a.adults(2), '2 дорослих');
    expect(SS9a.adults(21), '21 дорослий');
    expect(SS9a.children(1), '1 дитина');
    expect(SS9a.children(3), '3 дитини');
    expect(SS9a.children(5), '5 дітей');
    expect(SS9a.children(12), '12 дітей');
    expect(SS9a.tableLine(2, 1, 5500), '2 дорослих, 1 дитина · ≈ 5\u00A0500 ккал на день');
  });

  testWidgets('the table has a plate for everybody', (tester) async {
    SharedPreferences.setMockInitialValues({'family_v1': _family(2, 1)});
    await _pump(tester, const ProfileScreen());
    expect(find.byType(EmptyPlate), findsNWidgets(3));
    expect(find.text(SS9a.tableLine(2, 1, 5500)), findsOneWidget);
    expect(find.widgetWithText(TextButton, SS9a.change), findsOneWidget);
    expect(find.text(SS9a.groupLater), findsOneWidget);
    // The calories are in the table card only.
    expect(find.text(SS9a.calorieGoal), findsNothing);
  });

  testWidgets('a big family shows eight plates and the rest as a number', (tester) async {
    SharedPreferences.setMockInitialValues({'family_v1': _family(10, 0)});
    await _pump(tester, const ProfileScreen());
    expect(find.byType(EmptyPlate), findsNWidgets(maxTablePlates));
    expect(find.text(SS9a.morePlates(2)), findsOneWidget);
  });

  testWidgets('a guest without a family is invited, not forced', (tester) async {
    await _pump(tester, const ProfileScreen());
    expect(find.byType(EmptyPlate), findsOneWidget);
    expect(find.text(SS9a.addFamily), findsOneWidget);
    expect(find.text(SS9a.inviteLine), findsOneWidget);
    expect(find.text(SS9a.change), findsNothing);
    expect(find.widgetWithText(SettingsRow, S.accountGuest), findsOneWidget);
    expect(find.widgetWithText(SettingsRow, SS9a.signIn), findsOneWidget);
    expect(find.text(SS9a.kcal(2000)), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);
    expect(find.textContaining('Orario'), findsNothing);
  });

  for (final (allergens, value) in [
    ({Allergen.gluten, Allergen.nuts}, SS9a.cannot([Allergen.gluten, Allergen.nuts]
        .map((a) => allergenLabel(a).toLowerCase())
        .join(', '))),
    ({Allergen.gluten, Allergen.nuts, Allergen.eggs}, '3 алергени'),
  ]) {
    testWidgets('${allergens.length} allergens are shown as "$value"', (tester) async {
      await _pump(tester, const ProfileScreen(), overrides: [
        foodPreferencesValueProvider.overrideWithValue(FoodPreferences(allergens: allergens)),
      ]);
      expect(find.widgetWithText(SettingsRow, value), findsOneWidget);
    });
  }

  for (final (goal, value) in [
    (DietGoal.healthy, SS9a.noRestrictions),
    (DietGoal.lose, goalLabel(DietGoal.lose).toLowerCase()),
  ]) {
    testWidgets('without allergens the food row says "$value"', (tester) async {
      await _pump(tester, const ProfileScreen(), overrides: [
        foodPreferencesValueProvider.overrideWithValue(FoodPreferences(goal: goal)),
      ]);
      expect(find.widgetWithText(SettingsRow, value), findsOneWidget);
    });
  }

  testWidgets('a signed-in person has one row that opens the account', (tester) async {
    final users = StreamController<AuthUser?>();
    addTearDown(users.close);
    users.add(const AuthUser(uid: 'u1', displayName: 'Олена', email: 'olena@example.com'));
    await _pump(tester, const ProfileScreen(),
        overrides: [authUserProvider.overrideWith((ref) => users.stream)], ownAuth: true);

    expect(find.byType(AccountSection), findsNothing);
    expect(find.text(SS9a.signIn), findsNothing);
    final row = find.widgetWithText(SettingsRow, 'Олена');
    expect(find.descendant(of: row, matching: find.text('olena@example.com')), findsOneWidget);

    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byType(AccountPage), findsOneWidget);
    expect(find.byType(AccountSection), findsOneWidget);
    expect(find.text(S.signOut), findsOneWidget);

    users.add(null);
    await tester.pumpAndSettle();
    expect(find.byType(AccountPage), findsNothing);
    expect(find.byType(ProfileScreen), findsOneWidget);
  });

  testWidgets('a person without a name gets the word for the account', (tester) async {
    await _pump(tester, const ProfileScreen(), user: const AuthUser(uid: 'u1'));
    expect(find.widgetWithText(SettingsRow, S.account), findsOneWidget);
  });

  testWidgets('the app name line is for dev builds only', (tester) async {
    await _pump(tester, const ProfileScreen(), flavor: Flavor.dev);
    expect(find.text('Orario DEV · dev'), findsOneWidget);
  });

  testWidgets('unreadable settings are said and defaults are shown', (tester) async {
    await _pump(tester, const ProfileScreen(),
        overrides: [familyProvider.overrideWith(_BrokenFamily.new)]);
    expect(find.text(SS9a.readError), findsOneWidget);
    expect(find.text(SS9a.kcal(2000)), findsOneWidget);
  });

  testWidgets('the flavor line of the settings is for dev builds only', (tester) async {
    await _pump(tester, const SettingsScreen());
    expect(find.textContaining('Flavor'), findsNothing);
    expect(find.text(SS9a.approxPrices), findsOneWidget);
  });

  testWidgets('a dev build shows the flavor in the settings', (tester) async {
    await _pump(tester, const SettingsScreen(), flavor: Flavor.dev);
    expect(find.text('Flavor: dev'), findsOneWidget);
  });

  for (final (name, screen) in [
    ('profile', const ProfileScreen()),
    ('settings', const SettingsScreen()),
    ('backup', const BackupScreen()),
    ('account', const AccountPage()),
    ('group', const GroupScreen()),
  ]) {
    testWidgets('$name fits 320 wide with double text', (tester) async {
      SharedPreferences.setMockInitialValues({'family_v1': _family(6, 4)});
      tester.view
        ..physicalSize = const Size(320, 640)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await _pump(tester, screen,
          flavor: Flavor.dev,
          user: screen is AccountPage
              ? const AuthUser(uid: 'u1', displayName: 'Олена', email: 'olena@example.com')
              : null);
      final scroll = find.byType(CustomScrollView);
      for (var i = 0; i < 8; i++) {
        await tester.drag(scroll, const Offset(0, -500));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });
  }
}
