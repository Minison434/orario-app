import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/flavor.dart';
import '../../../core/l10n/s_r1.dart';
import '../../../core/l10n/s_s9a.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/money/money_format.dart';
import '../../../core/storage/safe_prefs.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/data/auth_providers.dart';
import '../../budget/data/budget_providers.dart';
import '../../family/data/family_providers.dart';
import '../../family/domain/family.dart';
import '../../family_group/data/data_scope.dart';
import '../../nutrition/data/nutrition_providers.dart';
import '../../nutrition/presentation/goal_dialog.dart';
import '../../portion/data/portion_providers.dart';
import '../../portion/domain/portion_profile.dart';
import '../../preferences/data/preferences_providers.dart';
import '../../preferences/domain/food_preferences.dart';
import '../../preferences/presentation/food_labels.dart';
import '../../settings/presentation/theme_mode_provider.dart';
import '../../stores/data/location_providers.dart';
import 'account_page.dart';
import 'settings_row.dart';
import 'table_card.dart';

/// The profile page (a tab): the family table, the account and the settings
/// grouped by food, money and the app.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  String _perPeriod(String period) => switch (period) {
        'day' => S.perDayLabel,
        'week' => S.perWeekLabel,
        _ => S.perMonthLabel,
      };

  Future<void> _editGoal(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await editCalorieGoal(context, ref);
    } on StorageWriteException {
      messenger.showSnackBar(const SnackBar(content: Text(SS9a.saveError)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final familyState = ref.watch(familyProvider);
    final budgetState = ref.watch(budgetProvider);
    final foodState = ref.watch(foodPreferencesProvider);
    final portionState = ref.watch(portionProfileProvider);
    final placeState = ref.watch(userLocationProvider);
    bool loading(AsyncValue<Object?> v) => v.isLoading && !v.hasValue && !v.hasError;
    final familyLoading = loading(familyState);
    final budgetLoading = loading(budgetState);
    final failed = <AsyncValue<Object?>>[familyState, budgetState, foodState, portionState, placeState]
        .any((v) => v.hasError);

    final budget = budgetState.hasError ? null : budgetState.value;
    final place = placeState.hasError ? null : placeState.value;
    final portion = (portionState.hasError ? null : portionState.value) ?? const PortionProfile();
    final food = ref.watch(foodPreferencesValueProvider);
    final family = ref.watch(familySummaryProvider);
    final goal = familyState.hasError
        ? ref.watch(calorieGoalProvider).value ?? defaultCalorieGoal
        : ref.watch(effectiveCalorieGoalProvider);
    final mode = ref.watch(themeModeProvider);
    final cloudOff = ref.watch(groupDataFactoryProvider) == null;
    final user = ref.watch(authUserProvider).value;
    final config = ref.watch(appConfigProvider);
    final muted = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

    return OPage(
      title: S.profile,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (failed) ...[
              const Text(SS9a.readError),
              const SizedBox(height: Gap.md),
            ],
            if (familyLoading)
              const Skeleton(height: 180, radius: Radii.card)
            else
              TableCard(
                family: familyState.hasError ? const FamilySummary([]) : family,
                kcal: goal,
              ),
            const SizedBox(height: Gap.xl),
            _Group(title: SS9a.foodSection, rows: [
              SettingsRow(
                title: S.foodPrefsTitle,
                value: switch (food.allergens.length) {
                  // Nothing is claimed until the preferences are read.
                  0 when !foodState.hasValue || foodState.hasError => null,
                  0 => food.goal == FoodPreferences.defaults.goal
                      ? SS9a.noRestrictions
                      : goalLabel(food.goal).toLowerCase(),
                  1 || 2 => SS9a.cannot([
                      for (final a in food.allergens) allergenLabel(a).toLowerCase(),
                    ].join(', ')),
                  final n => SS9a.allergenCount(n),
                },
                onTap: () => context.push('/food'),
              ),
              SettingsRow(
                title: S.portionTitle,
                value: portion.average == 100 ? SS9a.portionDefault : '${portion.average}%',
                onTap: () => context.push('/portion'),
              ),
              // With a family the number is in the table card above.
              if (familyLoading || familyState.hasError || family.isEmpty)
                SettingsRow(
                  title: SS9a.calorieGoal,
                  value: SS9a.kcal(goal),
                  loading: familyLoading,
                  onTap: familyLoading ? null : () => _editGoal(context, ref),
                ),
            ]),
            const SizedBox(height: Gap.xl),
            _Group(title: SS9a.moneySection, rows: [
              SettingsRow(
                title: S.budget,
                loading: budgetLoading,
                value: budget == null
                    ? S.notSetShort
                    : '${budget.amount.uahShort} ${_perPeriod(budget.period.name)}',
                onTap: () => context.push('/budget'),
              ),
              SettingsRow(
                title: SS9a.shops,
                loading: loading(placeState),
                value: place?.label ?? SS9a.notSpecified,
                onTap: () => context.push('/location'),
              ),
            ]),
            const SizedBox(height: Gap.xl),
            _Group(title: SS9a.appSection, rows: [
              if (user == null)
                SettingsRow(
                  title: S.accountGuest,
                  value: SS9a.signIn,
                  onTap: () => context.push('/auth/sign-in'),
                )
              else
                SettingsRow(
                  title: user.shownName.isEmpty ? S.account : user.shownName,
                  value: user.email,
                  // Over the tab bar, like the other pages opened from here.
                  onTap: () => Navigator.of(context, rootNavigator: true)
                      .push(MaterialPageRoute<void>(builder: (_) => const AccountPage())),
                ),
              SettingsRow(
                title: S.groupTitle,
                value: cloudOff ? SS9a.groupLater : null,
                onTap: () => context.push('/group'),
              ),
              SettingsRow(
                title: S.settings,
                value: switch (mode) {
                  ThemeMode.system => SS9a.themeSystemShort,
                  ThemeMode.light => SS9a.themeLightShort,
                  ThemeMode.dark => SS9a.themeDarkShort,
                },
                onTap: () => context.push('/settings'),
              ),
              SettingsRow(
                title: SR1.backup,
                onTap: () => context.push('/backup'),
              ),
              SettingsRow(
                title: SS9a.about,
                onTap: () => context.push('/about'),
              ),
            ]),
            if (config.isDev) ...[
              const SizedBox(height: Gap.lg),
              Text(
                '${config.appName} · ${config.flavor.name}',
                textAlign: TextAlign.center,
                style: muted,
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// A header and its rows.
class _Group extends StatelessWidget {
  const _Group({required this.title, required this.rows});

  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [SectionHeader(title), ...rows],
      );
}
