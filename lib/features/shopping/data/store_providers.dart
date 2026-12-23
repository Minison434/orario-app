import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/safe_prefs.dart';

import '../../planner/data/planner_providers.dart';
import '../../planner/domain/meal_plan.dart';
import '../../recipes/data/seed_repository.dart';
import '../../stores/data/location_providers.dart';
import '../domain/store_options.dart';
import 'pantry_provider.dart';
import 'shopping_period.dart';

const _chainKey = 'selected_chain_v1';

/// The chain the user chose to buy in (saved on the device). Null means
/// "the best option" (fewest demo prices, then the lowest total).
class SelectedChainNotifier extends AsyncNotifier<String?> {
  @override
  Future<String?> build() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_chainKey);
  }

  Future<void> select(String? chainId) async {
    final prefs = await SharedPreferences.getInstance();
    if (chainId == null) {
      await checkWrite(_chainKey, prefs.remove(_chainKey));
    } else {
      await checkWrite(_chainKey, prefs.setString(_chainKey, chainId));
    }
    state = AsyncData(chainId);
  }
}

final AsyncNotifierProvider<SelectedChainNotifier, String?> selectedChainProvider =
    AsyncNotifierProvider<SelectedChainNotifier, String?>(SelectedChainNotifier.new);

/// Ways to buy the planned list of the shopping period, one per chain.
final Provider<List<StoreOption>> storeOptionsProvider =
    Provider<List<StoreOption>>((ref) {
  final data = ref.watch(seedDataProvider).value;
  final plan = ref.watch(mealPlanProvider).value;
  final pantry = ref.watch(pantryIdsProvider);
  if (data == null || plan == null) return const [];
  return buildStoreOptions(
    plan: plan,
    range: ref.watch(shoppingRangeProvider),
    cityId: ref.watch(selectedCityProvider).id,
    prices: data.prices,
    ingredients: data.ingredients,
    recipes: data.recipesById,
    pantry: pantry,
  );
});

/// The option of the active chain, or the first option when that chain is
/// not among them. Null if there are no options.
final Provider<StoreOption?> selectedStoreOptionProvider =
    Provider<StoreOption?>((ref) {
  final options = ref.watch(storeOptionsProvider);
  if (options.isEmpty) return null;
  final chain = ref.watch(activeChainProvider);
  return options.firstWhere(
    (o) => o.chainId == chain,
    orElse: () => options.first,
  );
});

/// Chain used for prices everywhere in the app. The chosen one if it sells in
/// this city, else [defaultChain] (plan coverage, then distance). Does not
/// depend on the planner view or the shopping period. Null while the seed
/// data or the plan is loading.
final Provider<String?> activeChainProvider = Provider<String?>((ref) {
  final data = ref.watch(seedDataProvider).value;
  final plan = ref.watch(mealPlanProvider).value;
  final pantry = ref.watch(pantryIdsProvider);
  if (data == null || plan == null) return null;
  final cityId = ref.watch(selectedCityProvider).id;
  final cityPrices = data.prices.where((p) => p.cityId == cityId).toList();
  final real = realChains(cityPrices);
  final chains = real.isEmpty ? [demoChain] : real;
  final chosen = ref.watch(selectedChainProvider).value;
  if (chosen != null && chains.contains(chosen)) return chosen;
  final weekOptions = buildStoreOptions(
    plan: plan,
    range: DateRange.week(ref.watch(todayProvider)),
    cityId: cityId,
    prices: data.prices,
    ingredients: data.ingredients,
    recipes: data.recipesById,
    pantry: pantry,
  );
  final distances = {
    for (final e in ref.watch(nearestStoresProvider).entries)
      e.key: e.value.meters,
  };
  return defaultChain(
    weekOptions: weekOptions,
    cityPrices: cityPrices,
    distances: distances,
  );
});
