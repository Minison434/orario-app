import 'dart:convert';

import '../../../core/money/money.dart';
import '../../../core/units/quantity.dart';
import '../../portion/domain/portion_profile.dart';
import '../../preferences/domain/food_tags.dart';
import '../../prices/domain/price.dart';
import '../domain/cooking.dart';
import '../domain/ingredient.dart';
import '../domain/recipe.dart';
import '../domain/storage.dart';

Unit _unit(String name) => Unit.values.firstWhere(
      (u) => u.name == name,
      orElse: () => throw FormatException('Unknown unit "$name"'),
    );

Aisle _aisle(String name) => Aisle.values.firstWhere(
      (a) => a.name == name,
      orElse: () => throw FormatException('Unknown aisle "$name"'),
    );

/// Parses `ingredients.json` into a map keyed by ingredient id.
Map<String, Ingredient> parseIngredients(String json) {
  final list = jsonDecode(json) as List<dynamic>;
  final result = <String, Ingredient>{};
  for (final raw in list) {
    final m = raw as Map<String, dynamic>;
    final id = m['id'] as String;
    if (result.containsKey(id)) throw FormatException('Duplicate ingredient $id');
    result[id] = Ingredient(
      id: id,
      name: m['name'] as String,
      aisle: _aisle(m['aisle'] as String),
      gramsPerLiter: m['gramsPerLiter'] as int?,
      kcalPer100g: m['kcalPer100g'] as int?,
      proteinPer100g: (m['proteinPer100g'] as num?)?.toDouble(),
      fatPer100g: (m['fatPer100g'] as num?)?.toDouble(),
      carbsPer100g: (m['carbsPer100g'] as num?)?.toDouble(),
      gramsPerPiece: m['gramsPerPiece'] as int?,
      shelfLifeDays: m['shelfLifeDays'] as int?,
      allergens: _tags(Allergen.values, m['allergens'], id),
    );
  }
  return result;
}

/// A list of tag names (allergens, equipment); an unknown name is a data error.
Set<T> _tags<T extends Enum>(List<T> values, Object? raw, String id) {
  if (raw == null) return {};
  final byName = {for (final v in values) v.name: v};
  return {
    for (final name in raw as List<dynamic>)
      byName[name] ?? (throw FormatException('Unknown tag "$name" in $id')),
  };
}

Vessel _vessel(Object? raw, String id) {
  final m = raw as Map<String, dynamic>;
  final kind = VesselKind.values.firstWhere(
    (k) => k.name == m['kind'],
    orElse: () => throw FormatException('Unknown vessel "${m['kind']}" in $id'),
  );
  if (kind == VesselKind.tray) return const Vessel(kind: VesselKind.tray, size: 1);
  final size = (m['size'] as num).toDouble();
  if (size <= 0) throw FormatException('Bad vessel size in $id');
  return Vessel(kind: kind, size: size);
}

/// The portion group of a recipe; absent means none, an unknown name is a data error.
DishGroup? _portionGroup(Object? raw, String id) {
  if (raw == null) return null;
  for (final g in DishGroup.values) {
    if (g.name == raw) return g;
  }
  throw FormatException('Unknown portionGroup "$raw" in $id');
}

/// Optional link to the source video: https only, opened in the browser, never downloaded.
String? _videoUrl(Object? raw, String id) {
  if (raw == null) return null;
  final uri = raw is String ? Uri.tryParse(raw) : null;
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
    throw FormatException('Bad video link "$raw" in $id');
  }
  return raw as String;
}

Storage? _storage(Object? raw, String id) {
  if (raw == null) return null;
  final m = raw as Map<String, dynamic>;
  final fridge = m['fridge'] as int;
  final freezer = m['freezer'] as int?;
  if (fridge < 1 || fridge > 7) throw FormatException('Bad fridge days in $id');
  if (freezer != null && (freezer < 14 || freezer > 365)) throw FormatException('Bad freezer days in $id');
  return Storage(fridgeDays: fridge, freezerDays: freezer);
}

/// Parses `recipes.json`.
List<Recipe> parseRecipes(String json) {
  final list = jsonDecode(json) as List<dynamic>;
  final ids = <String>{};
  return [
    for (final raw in list)
      () {
        final m = raw as Map<String, dynamic>;
        final id = m['id'] as String;
        if (!ids.add(id)) throw FormatException('Duplicate recipe $id');
        return Recipe(
          id: id,
          title: m['title'] as String,
          servings: m['servings'] as int,
          minutes: m['minutes'] as int,
          ingredients: [
            for (final i in m['ingredients'] as List<dynamic>)
              RecipeIngredient(
                ingredientId: (i as Map<String, dynamic>)['id'] as String,
                quantity: Quantity.of(i['amount'] as num, _unit(i['unit'] as String)),
                displayUnit: _unit(i['unit'] as String),
              ),
          ],
          steps: (m['steps'] as List<dynamic>).cast<String>(),
          imageAsset: m['image'] as String?,
          videoUrl: _videoUrl(m['video'], id),
          storage: _storage(m['storage'], id),
          portionGroup: _portionGroup(m['portionGroup'], id),
          equipment: _tags(Equipment.values, m['equipment'], id),
          vessels: [for (final v in (m['vessels'] as List<dynamic>? ?? const [])) _vessel(v, id)],
          categories: [
            for (final c in (m['categories'] as List<dynamic>? ?? const []))
              RecipeCategory.values.firstWhere(
                (k) => k.name == c,
                orElse: () => throw FormatException('Unknown category "$c" in $id'),
              ),
          ],
        );
      }(),
  ];
}

/// Parses `prices_demo.csv`. All rows are marked as demo prices from
/// [PriceSourceType.manualCsv]. Header: city_id,ingredient_id,pack_amount,
/// pack_unit,price_kopecks.
List<Price> parseDemoPrices(String csv, {required DateTime observedAt}) {
  final lines = const LineSplitter().convert(csv).where((l) => l.trim().isNotEmpty);
  final result = <Price>[];
  for (final line in lines.skip(1)) {
    final c = line.split(',');
    // Optional 6th column: min_packs (minimum packs per order, default 1).
    if (c.length != 5 && c.length != 6) {
      throw FormatException('Bad price row: $line');
    }
    final minPacks = c.length == 6 ? int.parse(c[5].trim()) : 1;
    if (minPacks < 1) throw FormatException('Bad min_packs: $line');
    final cityId = c[0].trim();
    result.add(Price(
      ingredientId: c[1].trim(),
      storeId: 'demo_$cityId',
      cityId: cityId,
      price: Money(int.parse(c[4].trim())),
      packSize: Quantity.of(num.parse(c[2].trim()), _unit(c[3].trim())),
      observedAt: observedAt,
      sourceType: PriceSourceType.manualCsv,
      sourceRef: 'демо',
      confidence: Confidence.demo,
      minPacks: minPacks,
    ));
  }
  return result;
}

/// Splits one CSV line; double quotes may hold commas ("a, b").
List<String> splitCsvLine(String line) {
  final fields = <String>[];
  final buffer = StringBuffer();
  var inQuotes = false;
  for (var i = 0; i < line.length; i++) {
    final ch = line[i];
    if (ch == '"') {
      if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
        buffer.write('"');
        i++;
      } else {
        inQuotes = !inQuotes;
      }
    } else if (ch == ',' && !inQuotes) {
      fields.add(buffer.toString());
      buffer.clear();
    } else {
      buffer.write(ch);
    }
  }
  if (inQuotes) throw FormatException('Unclosed quote: $line');
  fields.add(buffer.toString());
  return fields;
}

/// A store chain whose public product pages were read into a price snapshot.
class SiteChain {
  const SiteChain({
    required this.id,
    required this.host,
    required this.asset,
    this.productPath = '/product/',
  });

  /// Chain id used in price store ids (`silpo_kyiv`).
  final String id;

  /// Site the prices were read from; also the price source reference.
  final String host;

  /// Bundled snapshot file.
  final String asset;

  /// Path of product pages on [host].
  final String productPath;

  String get productUrlPrefix => 'https://$host$productPath';

  static const silpo = SiteChain(id: 'silpo', host: 'silpo.ua', asset: 'assets/seed/prices_silpo.csv');
  static const fora = SiteChain(id: 'fora', host: 'fora.ua', asset: 'assets/seed/prices_fora.csv');
  static const novus = SiteChain(
    id: 'novus',
    host: 'novus.zakaz.ua',
    asset: 'assets/seed/prices_novus.csv',
    productPath: '/uk/products/',
  );
  static const atb = SiteChain(id: 'atb', host: 'www.atbmarket.com', asset: 'assets/seed/prices_atb.csv');
  static const all = [silpo, fora, novus, atb];
}

/// Parses a price snapshot read from public product pages of [chain]'s site.
/// Header: city_id,ingredient_id,pack_amount,pack_unit,
/// price_kopecks,min_packs,regular_kopecks,product_name,product_url,
/// observed_on. Source type is site_collection, confidence medium.
List<Price> parseSitePrices(String csv, SiteChain chain) {
  final lines = const LineSplitter().convert(csv).where((l) => l.trim().isNotEmpty);
  final result = <Price>[];
  for (final line in lines.skip(1)) {
    final c = splitCsvLine(line);
    if (c.length != 10) throw FormatException('Bad ${chain.id} price row: $line');
    final minPacks = int.parse(c[5].trim());
    if (minPacks < 1) throw FormatException('Bad min_packs: $line');
    final price = int.parse(c[4].trim());
    final regular = int.parse(c[6].trim());
    final url = c[8].trim();
    if (!url.startsWith(chain.productUrlPrefix)) {
      throw FormatException('Not a ${chain.host} product page: $url');
    }
    final cityId = c[0].trim();
    result.add(Price(
      ingredientId: c[1].trim(),
      storeId: '${chain.id}_$cityId',
      cityId: cityId,
      price: Money(price),
      packSize: Quantity.of(num.parse(c[2].trim()), _unit(c[3].trim())),
      observedAt: DateTime.parse(c[9].trim()),
      sourceType: PriceSourceType.siteCollection,
      sourceRef: chain.host,
      confidence: Confidence.medium,
      minPacks: minPacks,
      productName: c[7].trim(),
      sourceUrl: url,
      regularPrice: regular != price ? Money(regular) : null,
    ));
  }
  return result;
}
