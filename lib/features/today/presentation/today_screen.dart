import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/s_s1.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/widgets.dart';
import '../../own_recipes/data/own_recipes_providers.dart';
import '../../planner/data/planner_providers.dart';
import '../../planner/domain/meal_plan.dart';
import '../../planner/presentation/date_labels.dart';
import '../../recipes/data/seed_repository.dart';
import 'today_cards.dart';
import 'today_hero.dart';
import 'today_rail.dart';

/// Home screen: what is planned today and what it costs; the rest is a few
/// quiet rows.
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // The meal nearest to now may have changed while the app was away.
    _lifecycle = AppLifecycleListener(onResume: () => setState(() {}));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final data = ref.watch(seedDataProvider);
    final plan = ref.watch(mealPlanProvider);
    final now = ref.watch(clockProvider)();
    // Far from the priced city its bare name would read as the person's own address.
    final city = ref.watch(selectedCityProvider).name;
    final cityLabel = ref.watch(pricesApproximateProvider) ? SS1.pricesOf(city) : city;

    final List<Widget> children;
    if ((data.hasError && !data.hasValue) || (plan.hasError && !plan.hasValue)) {
      children = [
        ErrorState(onRetry: () {
          ref.invalidate(baseSeedProvider);
          ref.invalidate(ownRecipesProvider);
          ref.invalidate(seedDataProvider);
          ref.invalidate(mealPlanProvider);
        }),
      ];
    } else if (!data.hasValue || !plan.hasValue) {
      children = const [_TodaySkeleton()];
    } else {
      final week = DateRange.week(today);
      final weekEmpty = !plan.requireValue.entries.any((e) => week.contains(e.date));
      children = [
        const TodayHero(),
        if (weekEmpty) const EmptyWeek() else DaySchedule(now: now),
        const SizedBox(height: Gap.xl),
        const CaloriesRow(),
        const WeekRow(),
        const LeftoverRow(),
        const AddressRow(),
        const PriceNote(),
      ];
    }

    return OPage(
      title: S.navToday,
      subtitle: '${weekdayFull(today).toLowerCase()}, ${dayMonth(today)} · $cityLabel',
      actions: [
        IconButton(
          tooltip: SS1.place(city),
          onPressed: () => context.push('/location'),
          icon: const Icon(Icons.place_rounded),
        ),
      ],
      children: children,
    );
  }
}

/// The shape of the screen while the data loads: the hero and three rows.
class _TodaySkeleton extends StatelessWidget {
  const _TodaySkeleton();

  @override
  Widget build(BuildContext context) => Semantics(
        label: SCommon.loading,
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Skeleton(width: null, height: 148, radius: Radii.hero),
            SizedBox(height: Gap.xl),
            _SkeletonRow(),
            _SkeletonRow(),
            _SkeletonRow(),
          ],
        ),
      );
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.only(bottom: Gap.md),
        child: Row(
          children: [
            Skeleton(width: 56, height: 56),
            SizedBox(width: Gap.md),
            Expanded(child: Skeleton(width: null)),
          ],
        ),
      );
}
