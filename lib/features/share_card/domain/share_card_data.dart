import '../../../core/l10n/s_s11.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/money/money_format.dart';
import '../../planner/domain/cost_calculator.dart';
import '../../recipes/domain/ingredient.dart';
import '../../recipes/domain/recipe.dart';

/// Source name of bundled demo prices. Same value as `demoSource` in
/// price_label.dart; kept here so the domain layer does not import presentation.
const _demoSource = 'демо';

/// Maximum number of product names on the card.
const _maxIngredientNames = 6;

/// Store names for the known price sources (host -> display name).
const _storeNames = {
  'silpo.ua': 'Сільпо',
  'fora.ua': 'Фора',
  'novus.zakaz.ua': 'Novus',
  'www.atbmarket.com': 'АТБ',
};

/// Everything the share card shows, already turned into text.
class ShareCardData {
  const ShareCardData({
    required this.title,
    required this.meta,
    required this.priceText,
    required this.priceNote,
    required this.ingredients,
    this.moreText,
  });

  final String title;

  /// For example ['35 хв', '4 порції'].
  final List<String> meta;

  /// For example '25 грн за порцію'; null when there is no price.
  final String? priceText;

  /// For example 'ціни: Сільпо, жовтень 2026'; null when there is no price.
  final String? priceNote;

  /// At most [_maxIngredientNames] product names.
  final List<String> ingredients;

  /// "і ще N" for the products that are not named; null when all are.
  final String? moreText;
}

/// Builds the card texts for [recipe] cooked for [portions] portions.
ShareCardData buildShareCardData({
  required Recipe recipe,
  required int portions,
  required Map<String, Ingredient> catalog,
  DishCost? cost,
}) {
  final meta = <String>[
    if (recipe.minutes > 0) formatMinutes(recipe.minutes),
    servingsText(portions),
  ];

  final priceText = _priceText(cost);
  final priceNote = priceText == null ? null : _priceNote(cost!);

  final names = _productNames(recipe, catalog);
  final rest = names.length - _maxIngredientNames;

  return ShareCardData(
    title: recipe.title.trim(),
    meta: meta,
    priceText: priceText,
    priceNote: priceNote,
    ingredients: names.take(_maxIngredientNames).toList(),
    moreText: rest > 0 ? SS11.more(rest) : null,
  );
}

/// Price line, or null when there is no usable price or it rounds to 0 грн.
String? _priceText(DishCost? cost) {
  if (cost == null) return null;
  if (cost.sourceRefs.isEmpty) return null;
  if (cost.totalUsed.kopecks <= 0) return null;
  if (cost.oldestObservedAt == null) return null;
  if (cost.perServing.kopecks < 50) return null;

  final money = formatUah(cost.perServing, withKopecks: false);
  return cost.isComplete ? SS11.perServing(money) : SS11.fromPerServing(money);
}

/// Source line under the price. Called only when the price text is not null.
String _priceNote(DishCost cost) {
  final month = SS11.monthYear(cost.oldestObservedAt!);
  final real = cost.sourceRefs.where((s) => s != _demoSource).map(_storeName).toList()
    ..sort();
  final hasDemo = cost.sourceRefs.contains(_demoSource);

  if (real.isEmpty) return '${SS11.demoPrices}, $month';

  final names = [...real, if (hasDemo) SS11.partlyDemo].join(', ');
  return SS11.priceNote(names, month);
}

String _storeName(String ref) => _storeNames[ref] ?? ref;

/// Product names in recipe order, without repeats.
List<String> _productNames(Recipe recipe, Map<String, Ingredient> catalog) {
  final names = <String>[];
  final seen = <String>{};
  for (final line in recipe.ingredients) {
    final name = catalog[line.ingredientId]?.name ?? line.ingredientId;
    if (seen.add(name)) names.add(name);
  }
  return names;
}
