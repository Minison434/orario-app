import 'dart:convert';

import '../../recipes/data/seed_parser.dart';
import '../../recipes/domain/ingredient.dart';
import 'own_recipe.dart';
import 'recipe_text.dart';

/// Prefix of the ids of own products that come from the known-products dictionary: "own_p_k_`<dictionary id>`".
const knownPrefix = '${customPrefix}k_';

/// Common products that are not in the catalog. They stay own products (without a price), but get the
/// aisle, nutrition, allergens and the weight of a piece or a litre from the dictionary.
class KnownProducts {
  const KnownProducts([this.products = const {}, this.aliases = const {}]);

  /// By dictionary id.
  final Map<String, Ingredient> products;

  /// Other written names of a dictionary product, by dictionary id.
  final Map<String, List<String>> aliases;

  /// Reads `assets/seed/known_products.json`: {"source": ..., "products": [...]}.
  static KnownProducts parse(String json) {
    final map = jsonDecode(json) as Map<String, dynamic>;
    final list = map['products'] as List<dynamic>;
    final products = parseIngredients(jsonEncode(list));
    final aliases = <String, List<String>>{
      for (final raw in list)
        (raw as Map<String, dynamic>)['id'] as String: [
          for (final a in (raw['aliases'] as List<dynamic>?) ?? const <dynamic>[]) a as String,
        ],
    };
    return KnownProducts(products, aliases);
  }

  /// The dictionary product that [written] names (as typed in a recipe), or null. Only a whole name or
  /// a whole alias counts: "соус" is not "Соус рибний", "олії" is not "Олія оливкова".
  Ingredient? find(String written) {
    if (isWater(written)) return null;
    final names = {for (final e in products.entries) e.key: e.value.name};
    final id = matchCatalog(written, names, synonyms: aliases, wholeName: true);
    return id == null ? null : products[id];
  }

  /// [custom] with the data of its dictionary product: the id and the name stay the own ones.
  /// Any other product is returned as it is.
  Ingredient enrich(Ingredient custom) {
    if (!custom.id.startsWith(knownPrefix)) return custom;
    final known = products[custom.id.substring(knownPrefix.length)];
    if (known == null) return custom;
    return Ingredient(
      id: custom.id,
      name: custom.name,
      aisle: known.aisle,
      gramsPerLiter: known.gramsPerLiter,
      kcalPer100g: known.kcalPer100g,
      proteinPer100g: known.proteinPer100g,
      fatPer100g: known.fatPer100g,
      carbsPer100g: known.carbsPer100g,
      gramsPerPiece: known.gramsPerPiece,
      shelfLifeDays: known.shelfLifeDays,
      allergens: known.allergens,
    );
  }
}
