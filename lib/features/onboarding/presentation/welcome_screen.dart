import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/s_s8.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/money/money.dart';
import '../../../core/money/money_format.dart';
import '../../../core/storage/safe_prefs.dart';
import '../../../core/widgets/widgets.dart';
import '../../budget/data/budget_providers.dart';
import '../../family/data/family_providers.dart';
import '../../family/domain/family.dart';
import '../../planner/data/planner_providers.dart';
import '../../planner/domain/meal_plan.dart';
import '../../planner/presentation/auto_plan_sheet.dart';
import '../../preferences/data/preferences_providers.dart';
import '../../preferences/domain/food_preferences.dart';
import '../../preferences/presentation/food_labels.dart';
import '../../recipes/presentation/cover/empty_plate.dart';
import '../data/onboarding.dart';
import '../../../core/l10n/s_q1.dart';

/// Biggest weekly budget accepted in the questions (a typo guard).
const maxOnboardingBudgetUah = 1000000;

/// Shows the sheet that builds the first week. Replaced in tests.
typedef FirstPlanBuilder = Future<void> Function(BuildContext context);

/// First run: four short questions (who is at the table, meals, allergens, a weekly budget), then
/// the first week is built at once. Everything can be skipped and changed later in the profile.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key, this.firstPlan = showAutoPlanSheet});

  final FirstPlanBuilder firstPlan;

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  static const _steps = 4;

  int _step = 0;
  int _people = 1;
  bool _children = false;
  int _mainMeals = 3;
  bool _snacks = false;
  final _allergens = <Allergen>{};
  // Ids of the family members this screen has saved successfully.
  final _addedMembers = <String>[];
  final _budget = TextEditingController();
  String? _budgetError;
  bool _busy = false;

  @override
  void dispose() {
    _budget.dispose();
    super.dispose();
  }

  /// The weekly budget the person typed: null when empty, -1 when it is not a sensible number.
  int? _budgetUah() {
    final text = _budget.text.replaceAll(RegExp(r'\s'), '');
    if (text.isEmpty) return null;
    final n = int.tryParse(text);
    return (n == null || n < 1 || n > maxOnboardingBudgetUah) ? -1 : n;
  }

  Future<void> _skip() async {
    setState(() => _busy = true);
    if (!await _save(ref.read(onboardingDoneProvider.notifier).finish)) return;
    if (mounted) context.go('/today');
  }

  /// Runs [write]. When it fails the person is told and stays on the same step.
  Future<bool> _save(Future<void> Function() write) async {
    try {
      await write();
      return true;
    } on StorageWriteException {
      _saveFailed();
    } on StateError {
      _saveFailed();
    }
    return false;
  }

  void _saveFailed() {
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(SS8.saveFailed)));
  }

  Future<void> _finish() async {
    final budget = _budgetUah();
    if (budget == -1) {
      setState(() {
        _step = _steps - 1;
        _budgetError = S.welcomeBudgetInvalid;
      });
      return;
    }
    setState(() => _busy = true);

    final saved = await _save(() async {
      final prefs = ref.read(foodPreferencesValueProvider);
      await ref.read(foodPreferencesProvider.notifier).save(
            prefs.copyWith(mainMeals: _mainMeals, snacks: _snacks, allergens: {..._allergens}),
          );

      // Going through the questions saves at least one person: the first is "me" (an adult).
      // Two or more become family members; a child is only the last one, from two people.
      final family = ref.read(familyProvider.notifier);
      // Wait for the saved list first: adding before it is read would be overwritten by the read.
      final existing = await ref.read(familyProvider.future);
      // A retry after a failed save goes on from the members this screen already saved.
      if (existing.isEmpty || _addedMembers.isNotEmpty) {
        for (var i = _addedMembers.length; i < _people; i++) {
          final isLastChild = _people >= 2 && _children && i == _people - 1;
          final id = family.newId();
          await family.add(
            FamilyMember.of(id, isLastChild ? MemberType.child : MemberType.adult).copyWith(isSelf: i == 0),
          );
          _addedMembers.add(id);
        }
      }

      if (budget != null) {
        await ref.read(budgetProvider.notifier).set(PlanPeriod.week, Money.uah(budget));
      }
    });
    if (!saved) return;

    ref.read(plannerViewProvider.notifier).goToToday();
    if (!mounted) return;
    // The first week is offered while this screen is still open: marking the questions as done
    // first would send the router to Today and close this screen before the sheet could open.
    await widget.firstPlan(context);
    if (!await _save(ref.read(onboardingDoneProvider.notifier).finish)) return;
    if (mounted) context.go('/today');
  }

  /// One person more or less; children only make sense from two people.
  Widget _peopleStepper(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton.filledTonal(
            key: const ValueKey('people_minus'),
            tooltip: SCommon.decrease,
            onPressed: _people > 1 ? () => setState(() => _people--) : null,
            icon: const Icon(Icons.remove_rounded),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.x2),
            child: Text('$_people', style: AppText.of(context).heroMoney),
          ),
          IconButton.filledTonal(
            key: const ValueKey('people_plus'),
            tooltip: SCommon.increase,
            onPressed: _people < 8 ? () => setState(() => _people++) : null,
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      );

  Widget _plates() => Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: Gap.sm,
        runSpacing: Gap.sm,
        children: [
          for (var i = 0; i < _people; i++)
            EmptyPlate(size: _children && _people >= 2 && i == _people - 1 ? 32 : 44),
        ],
      );

  Widget _budgetStep(BuildContext context, TextStyle? note) {
    final budget = _budgetUah();
    String suggestion(int uah, {bool currency = false}) =>
        formatUah(Money.uah(uah), withKopecks: false, withCurrency: currency);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('welcome_budget'),
          controller: _budget,
          keyboardType: TextInputType.number,
          maxLength: 7,
          decoration: InputDecoration(
            hintText: S.welcomeBudgetHint,
            suffixText: SQ1.uah,
            counterText: '',
            errorText: _budgetError,
          ),
          onChanged: (_) => setState(() => _budgetError = null),
        ),
        const SizedBox(height: Gap.sm),
        Wrap(
          spacing: Gap.sm,
          runSpacing: Gap.sm,
          children: [
            for (final (uah, label) in [
              (1500, suggestion(1500)),
              (2500, suggestion(2500)),
              (4000, suggestion(4000, currency: true)),
            ])
              ActionChip(
                label: Text(label),
                onPressed: () => setState(() {
                  _budget.text = '$uah';
                  _budgetError = null;
                }),
              ),
          ],
        ),
        if (budget != null && budget != -1) ...[
          const SizedBox(height: Gap.md),
          Text(
            SS8.perDay(
              '${SCommon.approx}${formatUah(Money.uah(budget).dividedBy(7), withKopecks: false)}',
            ),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
        const SizedBox(height: Gap.xl),
        Text(SS8.budgetOptional, style: note),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final note = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final last = _step == _steps - 1;

    final body = switch (_step) {
      0 => _Question(
          title: S.welcomePeopleTitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _peopleStepper(context),
              const SizedBox(height: Gap.xl),
              _plates(),
              const SizedBox(height: Gap.xl),
              if (_people >= 2)
                SwitchListTile(
                  key: const ValueKey('children'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text(S.welcomeChildren),
                  value: _children,
                  onChanged: (v) => setState(() => _children = v),
                ),
            ],
          ),
        ),
      1 => _Question(
          title: S.welcomeMealsTitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
                key: const ValueKey('welcome_meals'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (value, label) in const [(2, S.foodMealsTwo), (3, S.foodMealsThree)]) ...[
                    _ChoiceCard(
                      label: label,
                      selected: _mainMeals == value,
                      onTap: () => setState(() => _mainMeals = value),
                    ),
                    const SizedBox(height: Gap.md),
                  ],
                ],
              ),
              SwitchListTile(
                key: const ValueKey('welcome_snacks'),
                contentPadding: EdgeInsets.zero,
                title: const Text(S.foodSnacks),
                value: _snacks,
                onChanged: (v) => setState(() => _snacks = v),
              ),
            ],
          ),
        ),
      2 => _Question(
          title: S.welcomeAllergensTitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: Gap.sm,
                runSpacing: Gap.sm,
                children: [
                  for (final a in Allergen.values)
                    FilterChip(
                      key: ValueKey('welcome_allergen_${a.name}'),
                      label: Text(allergenLabel(a)),
                      selected: _allergens.contains(a),
                      onSelected: (on) => setState(() => on ? _allergens.add(a) : _allergens.remove(a)),
                    ),
                ],
              ),
              const SizedBox(height: Gap.md),
              Text(S.foodAllergensHint, style: note),
            ],
          ),
        ),
      _ => _Question(title: S.welcomeBudgetTitle, child: _budgetStep(context, note)),
    };

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.sm, 0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: Gap.contentMaxWidth),
                  child: Row(
                    children: [
                      Expanded(child: _Segments(step: _step, total: _steps)),
                      const SizedBox(width: Gap.sm),
                      // Never wider than most of the row: a huge font shrinks the word instead.
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.65),
                        child: TextButton(
                          key: const ValueKey('welcome_skip'),
                          onPressed: _busy ? null : _skip,
                          child: const FittedBox(fit: BoxFit.scaleDown, child: Text(S.welcomeSkip)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                key: ValueKey(_step),
                padding: const EdgeInsets.all(Gap.lg),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: Gap.contentMaxWidth),
                    child: SizedBox(width: double.infinity, child: body),
                  ),
                ),
              ),
            ),
            _BottomBar(
              primaryLabel: last ? S.welcomeMakePlan : S.cookNext,
              onPrimary: _busy ? null : (last ? _finish : () => setState(() => _step++)),
              showBack: _step > 0,
              onBack: _busy ? null : () => setState(() => _step--),
            ),
          ],
        ),
      ),
    );
  }
}

class _Question extends StatelessWidget {
  const _Question({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(title, style: AppText.of(context).question)),
          const SizedBox(height: Gap.x2),
          child,
        ],
      );
}

/// Progress through the questions: one segment per step.
class _Segments extends StatelessWidget {
  const _Segments({required this.step, required this.total});

  final int step;
  final int total;

  @override
  Widget build(BuildContext context) => Semantics(
        label: SS8.stepOf(step + 1, total),
        child: Row(
          children: [
            for (var i = 0; i < total; i++) ...[
              if (i > 0) const SizedBox(width: Gap.xs),
              Expanded(
                child: Container(
                  height: Gap.sm,
                  decoration: BoxDecoration(
                    color: i <= step
                        ? Theme.of(context).colorScheme.primary
                        : AppColors.of(context).highlight,
                    borderRadius: BorderRadius.circular(Radii.badge),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
}

/// A big card that is one of several choices.
class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final ink = selected ? scheme.onPrimaryContainer : scheme.onSurface;

    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: Material(
          color: selected ? scheme.primaryContainer : colors.card,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.card),
            side: BorderSide(
              color: selected ? scheme.primary : scheme.outline,
              width: selected ? 2 : 1,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.x2),
              child: Row(
                children: [
                  Icon(
                    selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                    color: selected ? scheme.primary : scheme.outline,
                  ),
                  const SizedBox(width: Gap.md),
                  Expanded(child: Text(label, style: theme.textTheme.titleMedium?.copyWith(color: ink))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The bar stuck to the bottom, like [ActionBar] but with keys on its buttons.
class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.primaryLabel,
    required this.onPrimary,
    required this.showBack,
    required this.onBack,
  });

  final String primaryLabel;
  final VoidCallback? onPrimary;
  final bool showBack;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final scaler = MediaQuery.textScalerOf(context);

    double textWidth(String value) {
      final painter = TextPainter(
        text: TextSpan(text: value, style: theme.textTheme.labelLarge),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final primary = FilledButton(
      key: const ValueKey('welcome_next'),
      onPressed: onPrimary,
      child: Text(primaryLabel, textAlign: TextAlign.center),
    );
    final back = showBack
        ? FilledButton.tonal(
            key: const ValueKey('welcome_back'),
            onPressed: onBack,
            child: const Text(S.cookPrev, textAlign: TextAlign.center),
          )
        : null;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.card,
        boxShadow: Shadows.e2(theme.brightness),
        border: theme.brightness == Brightness.dark
            ? Border(top: BorderSide(color: colors.hairline))
            : null,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Gap.contentMaxWidth),
              child: LayoutBuilder(builder: (context, box) {
                var needed = textWidth(primaryLabel) + Gap.x4;
                if (showBack) needed += textWidth(S.cookPrev) + Gap.x4 + Gap.sm;
                if (needed <= box.maxWidth) {
                  return Row(
                    children: [
                      if (back != null) ...[back, const SizedBox(width: Gap.sm)],
                      Expanded(child: primary),
                    ],
                  );
                }
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    primary,
                    if (back != null) ...[const SizedBox(height: Gap.sm), back],
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}
