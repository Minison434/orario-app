import 'dart:ui' show Color;

import 'package:flutter/foundation.dart' show listEquals, setEquals;

import '../../../../core/units/quantity.dart';
import '../../../portion/domain/portion_profile.dart';
import '../../domain/cooking.dart';
import '../../domain/recipe.dart';
import 'ingredient_colors.dart';
import 'paint_kit.dart';

/// What the dish looks like from above: each value has its own composition.
enum DishArchetype {
  clearSoup,
  creamSoup,
  porridge,
  leafSalad,
  choppedSalad,
  layeredSalad,
  omelette,
  friedEggs,
  boiledEggs,
  thinPancakes,
  thickPancakes,
  cutlets,
  meatWithSide,
  pasta,
  noodles,
  grains,
  stew,
  potatoes,
  vegetables,
  burger,
  sandwiches,
  rolls,
  pie,
  loaf,
  cookies,
  buns,
  casserole,
  dumplings,
  stuffed,
  dip,
  drink,
  dessert,
}

/// A finer choice inside an archetype.
enum CoverVariant {
  standard,
  // sandwiches
  toasts,
  hotDog,
  baguette,
  canape,
  croutons,
  frenchToast,
  pizza,
  // meat
  chops,
  schnitzel,
  drumsticks,
  fish,
  sausages,
  herring,
  // cutlets
  meatballs,
  nuggets,
  // potatoes
  wedges,
  chips,
  fried,
  boiled,
  accordion,
  smashed,
  mash,
  // other
  elbows,
  filled,
  peppers,
  cabbageRolls,
  battered,
  apples,
  mug,
  layered,
  // dumplings and pancakes
  lazy,
  okonomi,
  // eggs in tomato sauce
  saucy,
  // sweets
  pudding,
  kissel,
  sorbet,
  curd,
  balls,
  brownie,
  // carrot in long thin threads
  julienne,
  // rice under a red lentil sauce
  dal,
}

enum CoverVessel { bowl, plate, pan, board, bakingDish, pot, glass }

/// Tablecloth tones by the main category.
enum ClothTone { ochre, cream, green, linen, rose, slate }

enum Garnish {
  sourCream,
  dill,
  parsley,
  springOnion,
  creamSwirl,
  croutons,
  oil,
  butter,
  honey,
  berries,
  nuts,
  raisins,
  lemon,
  sugar,
  cocoa,
  chili,
  garlic,
}

/// [herb] is parsley; every prop stands for a product of the recipe.
enum CoverProp { herb, dill, garlic, lemon, berries, beans, tomato, mushroom, bread }

/// A visible product on the dish.
class CoverPiece {
  const CoverPiece(this.id, this.color, this.accent, this.shape);

  final String id;
  final Color color;
  final Color? accent;
  final PieceShape shape;

  @override
  bool operator ==(Object other) =>
      other is CoverPiece && other.id == id && other.color == color && other.accent == accent && other.shape == shape;

  @override
  int get hashCode => Object.hash(id, color, accent, shape);
}

/// Everything the painter needs; a pure function of the recipe.
class CoverSpec {
  const CoverSpec({
    required this.seed,
    required this.archetype,
    required this.variant,
    required this.vessel,
    required this.cloth,
    required this.base,
    required this.accent,
    required this.pieces,
    required this.garnish,
    this.prop,
    this.ids = const {},
  });

  final int seed;
  final DishArchetype archetype;
  final CoverVariant variant;
  final CoverVessel vessel;
  final ClothTone cloth;

  /// Colour of the broth, sauce, dough or filling.
  final Color base;

  /// Colour of the second most visible part.
  final Color accent;

  /// The main visible products, the most visible first (at most 5).
  final List<CoverPiece> pieces;
  final List<Garnish> garnish;

  /// The one quiet thing beside the dish; null when there is none.
  final CoverProp? prop;

  /// Every product of the recipe: nothing edible is drawn without one.
  final Set<String> ids;

  /// Whether the recipe has a product that justifies drawing [food].
  bool backs(String food) => productsBehind(food).any(ids.contains);

  /// The colours that fill the dish (base first).
  List<Color> get fillColors => {base, accent, for (final p in pieces) p.color}.toList();

  bool has(Garnish g) => garnish.contains(g);

  @override
  bool operator ==(Object other) =>
      other is CoverSpec &&
      other.seed == seed &&
      other.archetype == archetype &&
      other.variant == variant &&
      other.vessel == vessel &&
      other.cloth == cloth &&
      other.base == base &&
      other.accent == accent &&
      listEquals(other.pieces, pieces) &&
      listEquals(other.garnish, garnish) &&
      other.prop == prop &&
      setEquals(other.ids, ids);

  @override
  int get hashCode => Object.hash(
      seed, archetype, variant, vessel, cloth, base, accent, Object.hashAll(pieces), Object.hashAll(garnish), prop);
}

/// FNV-1a, 32 bit: stable between runs, unlike [String.hashCode].
int stableHash(String text) {
  var h = 0x811C9DC5;
  for (final unit in text.codeUnits) {
    h = ((h ^ unit) * 0x01000193) & 0xFFFFFFFF;
  }
  return h;
}

/// Ids the keyword rules get wrong.
const _overrides = <String, (DishArchetype, CoverVariant)>{
  'egg_in_bread': (DishArchetype.sandwiches, CoverVariant.toasts),
  'fried_egg_toast': (DishArchetype.sandwiches, CoverVariant.toasts),
  'hot_honey_eggs': (DishArchetype.sandwiches, CoverVariant.toasts),
  'boiled_eggs_toast': (DishArchetype.boiledEggs, CoverVariant.standard),
  'stuffed_eggs': (DishArchetype.boiledEggs, CoverVariant.filled),
  'rice_egg_soy_jp': (DishArchetype.grains, CoverVariant.standard),
  'banana_pancakes_oats': (DishArchetype.thickPancakes, CoverVariant.standard),
  'lazy_vareniki': (DishArchetype.dumplings, CoverVariant.lazy),
  'lazy_dumplings_no_dough': (DishArchetype.cutlets, CoverVariant.meatballs),
  'lazy_cabbage_rolls': (DishArchetype.cutlets, CoverVariant.meatballs),
  'potato_zrazy': (DishArchetype.cutlets, CoverVariant.standard),
  'pancakes_meat': (DishArchetype.thinPancakes, CoverVariant.filled),
  'rice_paper_bagels': (DishArchetype.buns, CoverVariant.filled),
  'sausage_dough': (DishArchetype.buns, CoverVariant.sausages),
  'yogurt_oat_bowl': (DishArchetype.porridge, CoverVariant.standard),
  'yogurt_tiramisu_dessert': (DishArchetype.dessert, CoverVariant.layered),
  'cabbage_pancake_jp': (DishArchetype.thickPancakes, CoverVariant.okonomi),
  'mannik': (DishArchetype.casserole, CoverVariant.standard),
  'quick_pickled_cucumbers': (DishArchetype.vegetables, CoverVariant.standard),
  'tomato_cheese_garlic': (DishArchetype.choppedSalad, CoverVariant.standard),
  'pumpkin_rice_porridge': (DishArchetype.porridge, CoverVariant.standard),
  'potato_sausages': (DishArchetype.meatWithSide, CoverVariant.sausages),
  'sausages_mash': (DishArchetype.meatWithSide, CoverVariant.sausages),
  'herring_potato': (DishArchetype.meatWithSide, CoverVariant.herring),
  'pork_roast_potato': (DishArchetype.stew, CoverVariant.standard),
  'stewed_potato_pork': (DishArchetype.stew, CoverVariant.standard),
  'mushrooms_sour_cream': (DishArchetype.stew, CoverVariant.standard),
  'liver_sour_cream': (DishArchetype.stew, CoverVariant.standard),
  'chicken_sour_cream': (DishArchetype.stew, CoverVariant.standard),
  'chickpea_potato_tomato': (DishArchetype.stew, CoverVariant.standard),
  'lobio_walnuts': (DishArchetype.stew, CoverVariant.standard),
  'chakhokhbili_potato': (DishArchetype.stew, CoverVariant.standard),
  'nikujaga_pork': (DishArchetype.stew, CoverVariant.standard),
  'broccoli_pepper_frittata': (DishArchetype.omelette, CoverVariant.standard),
  'tuna_potato_frittata': (DishArchetype.omelette, CoverVariant.standard),
  'potato_tortilla_es': (DishArchetype.omelette, CoverVariant.standard),
  'shakshuka_pepper_tomato': (DishArchetype.friedEggs, CoverVariant.standard),
  'tomato_egg_rice_cn': (DishArchetype.friedEggs, CoverVariant.standard),
  'kulish_chicken_millet': (DishArchetype.porridge, CoverVariant.standard),
  'risotto_pumpkin_chicken': (DishArchetype.grains, CoverVariant.standard),
  'hrechanyky_tomato': (DishArchetype.cutlets, CoverVariant.standard),
  'sweet_sour_hake_cn': (DishArchetype.meatWithSide, CoverVariant.fish),
  'breakfast_burrito_egg_beans': (DishArchetype.rolls, CoverVariant.standard),
  'veggie_spring_rolls': (DishArchetype.rolls, CoverVariant.standard),
  'cottage_cheese_cucumber_herbs': (DishArchetype.choppedSalad, CoverVariant.standard),
  'cottage_cheese_banana_berry': (DishArchetype.dessert, CoverVariant.standard),
  'potato_rosti_fried_egg': (DishArchetype.thickPancakes, CoverVariant.standard),
  'tuna_stuffed_eggs': (DishArchetype.boiledEggs, CoverVariant.filled),
  'microwave_apple_curd': (DishArchetype.dessert, CoverVariant.apples),
  'chickpea_tomato_soup': (DishArchetype.clearSoup, CoverVariant.standard),
  'roasted_pumpkin_garlic': (DishArchetype.vegetables, CoverVariant.fried),
  'crispy_chickpeas': (DishArchetype.vegetables, CoverVariant.standard),
  'bean_brownie': (DishArchetype.loaf, CoverVariant.brownie),
  'honey_pumpkin': (DishArchetype.vegetables, CoverVariant.fried),
  'caramel_bananas': (DishArchetype.vegetables, CoverVariant.standard),
  'hake_potato_tomato': (DishArchetype.stew, CoverVariant.standard),
};

(DishArchetype, CoverVariant) _classify(Recipe r, Set<String> ids) {
  final fixed = _overrides[r.id];
  if (fixed != null) return fixed;
  final t = r.title.toLowerCase();
  final c = r.categories.toSet();
  bool has(List<String> words) => words.any(t.contains);
  (DishArchetype, CoverVariant) a(DishArchetype d, [CoverVariant v = CoverVariant.standard]) => (d, v);

  if (has(['смузі', 'коктейль', 'лимонад', 'компот', 'узвар'])) return a(DishArchetype.drink);
  if (c.contains(RecipeCategory.soups) || has(['суп', 'борщ', 'солянка', 'бульйон', 'юшка', 'окрошка', 'щі '])) {
    return has(['крем', 'суп-пюре', 'томатний суп', 'сирний суп'])
        ? a(DishArchetype.creamSoup)
        : a(DishArchetype.clearSoup);
  }
  if (has(['бургер'])) return a(DishArchetype.burger);
  if (has(['хот-дог'])) return a(DishArchetype.sandwiches, CoverVariant.hotDog);
  if (has(['ліниві вареник'])) return a(DishArchetype.dumplings, CoverVariant.lazy);
  if (has(['вареник', 'пельмен'])) return a(DishArchetype.dumplings);
  if (has(['сирник', 'оладк', 'деруни'])) return a(DishArchetype.thickPancakes);
  if (has(['клярі'])) return a(DishArchetype.thickPancakes, CoverVariant.battered);
  if (has(['млинц', 'налисник', 'крепи'])) return a(DishArchetype.thinPancakes);
  if (has(['омлет'])) return a(DishArchetype.omelette);
  if (has(['яєчня', 'яєшня', 'шакшук'])) return a(DishArchetype.friedEggs);
  if (has(['лаваш', 'буріто', 'шаурм', 'рулет'])) return a(DishArchetype.rolls);
  if (has(['піца-тост'])) return a(DishArchetype.sandwiches, CoverVariant.pizza);
  if (has(['солодкі грінки'])) return a(DishArchetype.sandwiches, CoverVariant.frenchToast);
  if (has(['грінки'])) return a(DishArchetype.sandwiches, CoverVariant.croutons);
  if (has(['гренки'])) return a(DishArchetype.sandwiches, CoverVariant.frenchToast);
  if (has(['канапе'])) return a(DishArchetype.sandwiches, CoverVariant.canape);
  if (has(['багет', 'брускет'])) return a(DishArchetype.sandwiches, CoverVariant.baguette);
  if (has(['бутерброд', 'тост', 'сендвіч'])) return a(DishArchetype.sandwiches, CoverVariant.toasts);
  if (has(['шарлотк', 'пиріг', 'чізкейк', 'тарт'])) return a(DishArchetype.pie);
  if (has(['у чашці'])) return a(DishArchetype.dessert, CoverVariant.mug);
  if (has(['брауні'])) return a(DishArchetype.loaf, CoverVariant.brownie);
  if (has(['кекс', 'рулет солодкий'])) return a(DishArchetype.loaf);
  if (has(['печиво'])) return a(DishArchetype.cookies);
  if (has(['пампушк', 'булочк', 'в тісті'])) return a(DishArchetype.buns);
  if (has(['запечені яблук'])) return a(DishArchetype.dessert, CoverVariant.apples);
  if (has(['тірамісу'])) return a(DishArchetype.dessert, CoverVariant.layered);
  if (has(['пудинг', 'тірамісу', 'десерт', 'мус ', 'желе'])) return a(DishArchetype.dessert);
  if (has(['запіканк', 'лазань', 'запечена з сиром', 'запечені з помідорами'])) return a(DishArchetype.casserole);
  if (has(['перці', 'перець фарш'])) return a(DishArchetype.stuffed, CoverVariant.peppers);
  if (has(['голубц'])) return a(DishArchetype.stuffed, CoverVariant.cabbageRolls);
  if (has(['хумус', 'ікра', 'паштет', 'закуска з плавленого', 'соус ', 'намазк'])) return a(DishArchetype.dip);
  if (c.contains(RecipeCategory.salads) || has(['салат', 'вінегрет', 'олів', 'мімоза', 'під шубою'])) {
    if (has(['під шубою', 'мімоза', 'олів'])) return a(DishArchetype.layeredSalad);
    return ids.contains('lettuce') ? a(DishArchetype.leafSalad) : a(DishArchetype.choppedSalad);
  }
  if (has(['тефтел', 'фрикадел', 'кульки'])) return a(DishArchetype.cutlets, CoverVariant.meatballs);
  if (has(['нагетс'])) return a(DishArchetype.cutlets, CoverVariant.nuggets);
  if (has(['котлет', 'биточ', 'зрази'])) return a(DishArchetype.cutlets);
  if (has(['локшин', 'рамен', 'удон'])) return a(DishArchetype.noodles);
  if (has(['макарон', 'паста', 'спагеті'])) {
    final strands = ids.contains('tomato') || ids.contains('minced_meat') || has(['паста']);
    final short = has(['по-флотськи', 'сосиск']) || !strands;
    return a(DishArchetype.pasta, short ? CoverVariant.elbows : CoverVariant.standard);
  }
  if (has(['шніцель'])) return a(DishArchetype.meatWithSide, CoverVariant.schnitzel);
  if (has(['відбивн'])) return a(DishArchetype.meatWithSide, CoverVariant.chops);
  if (has(['гуляш', 'рагу', 'тушков', 'чилі', 'бефстроганов', 'печеня'])) return a(DishArchetype.stew);
  if (has(['каша', 'вівсянка'])) return a(DishArchetype.porridge);
  if (has(['плов', 'рис', 'гречк', 'пшоно', 'перловк', 'булгур', 'кускус'])) return a(DishArchetype.grains);
  if (has(['гомілк', 'курка в', 'крильц', 'стегн'])) return a(DishArchetype.meatWithSide, CoverVariant.drumsticks);
  if (has(['хек', 'риб', 'лосос', 'скумбр'])) return a(DishArchetype.meatWithSide, CoverVariant.fish);
  if (has(['пюре'])) return a(DishArchetype.potatoes, CoverVariant.mash);
  if (has(['чіпси', 'хрустк'])) return a(DishArchetype.potatoes, CoverVariant.chips);
  if (has(['гармошк'])) return a(DishArchetype.potatoes, CoverVariant.accordion);
  if (has(['розтоптан'])) return a(DishArchetype.potatoes, CoverVariant.smashed);
  if (has(['смажена картопл'])) return a(DishArchetype.potatoes, CoverVariant.fried);
  if (has(['по-селянськи'])) return a(DishArchetype.potatoes, CoverVariant.wedges);
  if (has(['курк', 'куряч', 'свинин', 'яловичин', 'м\'яс', 'печінк'])) return a(DishArchetype.meatWithSide);
  if (has(['картопл'])) {
    return a(DishArchetype.potatoes, has(['печен']) ? CoverVariant.wedges : CoverVariant.boiled);
  }
  if (has(['овоч', 'капуст', 'кабачк', 'броколі', 'баклажан', 'квасол'])) {
    return a(DishArchetype.vegetables, has(['смажен', 'печен']) ? CoverVariant.fried : CoverVariant.standard);
  }

  // No keyword (recipes of one's own): look at the groups and products.
  switch (r.portionGroup) {
    case DishGroup.soup:
      return a(DishArchetype.clearSoup);
    case DishGroup.pasta:
      return a(DishArchetype.pasta);
    case DishGroup.porridge:
      return a(DishArchetype.porridge);
    case DishGroup.salad:
      return a(DishArchetype.choppedSalad);
    case DishGroup.potatoCutlet:
      return a(DishArchetype.meatWithSide);
    case null:
      break;
  }
  if (c.contains(RecipeCategory.desserts)) return a(DishArchetype.dessert);
  if (c.contains(RecipeCategory.sandwiches)) return a(DishArchetype.sandwiches, CoverVariant.toasts);
  return a(DishArchetype.stew);
}

/// A closer look at the products, for dishes the composition alone does not
/// tell apart.
CoverVariant _refine(Recipe r, Set<String> ids, DishArchetype a, CoverVariant v) {
  if (v != CoverVariant.standard) return v;
  final t = r.title.toLowerCase();
  bool has(String id) => ids.contains(id);
  bool named(List<String> words) => words.any(t.contains);
  switch (a) {
    case DishArchetype.friedEggs:
      final sauce = has('tomato_paste') || named(['шакшук']) && productsBehind('red_sauce').any(has);
      return sauce ? CoverVariant.saucy : v;
    case DishArchetype.dessert:
      if (named(['сорбет', 'морозиво'])) return CoverVariant.sorbet;
      if (has('cocoa') && has('cornstarch')) return CoverVariant.pudding;
      const batter = {'flour', 'egg', 'milk', 'cream', 'yogurt', 'cottage_cheese', 'oats', 'banana', 'ladyfingers'};
      if (named(['цукерк', 'трюфел']) ||
          has('cocoa') && (has('raisins') || has('walnuts')) && !ids.any(batter.contains)) {
        return CoverVariant.balls;
      }
      if (has('cottage_cheese') && !has('cocoa')) return CoverVariant.curd;
      final fruit = has('frozen_berries') || has('jam') || has('apple');
      return has('cornstarch') && fruit && !has('milk') ? CoverVariant.kissel : v;
    case DishArchetype.loaf:
      return has('cocoa') && !has('flour') ? CoverVariant.brownie : v;
    case DishArchetype.choppedSalad || DishArchetype.vegetables:
      // Carrot and nothing else to see, pickled: the Korean kind.
      final only = ids.where((id) => lookOf(id).shape != PieceShape.none).toList();
      final korean = only.length == 1 && only.single == 'carrot' && (has('vinegar') || named(['по-корейськ']));
      return korean ? CoverVariant.julienne : v;
    case DishArchetype.grains:
      return has('lentils') && named(['червон', 'дал ']) ? CoverVariant.dal : v;
    default:
      return v;
  }
}

CoverVessel _vesselFor(Recipe r, DishArchetype a, CoverVariant v) {
  final vessel = _guessVessel(r, a, v);
  // Only the picture: what the person has said stays in the recipe.
  final soup = a == DishArchetype.clearSoup || a == DishArchetype.creamSoup;
  if (soup && const {CoverVessel.plate, CoverVessel.board, CoverVessel.glass}.contains(vessel)) {
    return CoverVessel.bowl;
  }
  // The mug of a mug cake is drawn as a glass vessel.
  if (vessel == CoverVessel.glass && a != DishArchetype.drink && v != CoverVariant.mug) return CoverVessel.bowl;
  return vessel;
}

CoverVessel _guessVessel(Recipe r, DishArchetype a, CoverVariant v) {
  // What the person said wins over the guess.
  final said = r.vessel;
  if (said != null) {
    return switch (said) {
      OwnVessel.bowl => CoverVessel.bowl,
      OwnVessel.plate => CoverVessel.plate,
      OwnVessel.pan => CoverVessel.pan,
      OwnVessel.board => CoverVessel.board,
      OwnVessel.bakingDish => CoverVessel.bakingDish,
      OwnVessel.pot => CoverVessel.pot,
      OwnVessel.glass => CoverVessel.glass,
    };
  }
  final first = r.vessels.isEmpty ? null : r.vessels.first.kind;
  switch (a) {
    case DishArchetype.clearSoup:
    case DishArchetype.creamSoup:
    case DishArchetype.porridge:
    case DishArchetype.choppedSalad:
    case DishArchetype.leafSalad:
    case DishArchetype.noodles:
    case DishArchetype.dip:
      return CoverVessel.bowl;
    case DishArchetype.omelette:
    case DishArchetype.friedEggs:
      return CoverVessel.pan;
    case DishArchetype.potatoes:
      if (v == CoverVariant.mash) return CoverVessel.plate;
      if (v == CoverVariant.fried) return CoverVessel.pan;
      if (v == CoverVariant.boiled) return CoverVessel.plate;
      return CoverVessel.bakingDish;
    case DishArchetype.burger:
    case DishArchetype.sandwiches:
    case DishArchetype.rolls:
    case DishArchetype.loaf:
    case DishArchetype.cookies:
    case DishArchetype.buns:
      return CoverVessel.board;
    case DishArchetype.pie:
      return CoverVessel.board;
    case DishArchetype.casserole:
    case DishArchetype.stuffed:
      return CoverVessel.bakingDish;
    case DishArchetype.stew:
      return first == VesselKind.pot ? CoverVessel.pot : CoverVessel.pan;
    case DishArchetype.drink:
      return CoverVessel.glass;
    case DishArchetype.dessert:
      if (v == CoverVariant.mug) return CoverVessel.glass;
      if (v == CoverVariant.layered || v == CoverVariant.balls) return CoverVessel.plate;
      return v == CoverVariant.apples ? CoverVessel.bakingDish : CoverVessel.bowl;
    case DishArchetype.vegetables:
      return first == VesselKind.tray ? CoverVessel.bakingDish : CoverVessel.bowl;
    case DishArchetype.layeredSalad:
    case DishArchetype.boiledEggs:
    case DishArchetype.thinPancakes:
    case DishArchetype.thickPancakes:
    case DishArchetype.cutlets:
    case DishArchetype.meatWithSide:
    case DishArchetype.pasta:
    case DishArchetype.grains:
    case DishArchetype.dumplings:
      return CoverVessel.plate;
  }
}

/// Mass in grams, close enough to rank the products.
double _mass(Quantity q) =>
    q.dimension == Dimension.count ? q.milli * 0.06 : q.milli / 1000;

Color _mix(Map<Color, double> weighted, Color fallback) {
  var total = 0.0, r = 0.0, g = 0.0, b = 0.0;
  weighted.forEach((c, w) {
    total += w;
    r += c.r * w;
    g += c.g * w;
    b += c.b * w;
  });
  if (total <= 0) return fallback;
  return Color.from(alpha: 1, red: r / total, green: g / total, blue: b / total);
}

const _broth = Color(0xFFDDA549);

/// Base colour by pigment: the strong colour wins, not the heavy product.
Color _baseColor(Recipe r, DishArchetype a) {
  // Squared tint: beet must not be washed out by potato and pork.
  Map<Color, double> pigments(double minTint) {
    final out = <Color, double>{};
    for (final i in r.ingredients) {
      final look = lookOf(i.ingredientId);
      if (look.tint < minTint) continue;
      final w = _mass(i.quantity) * look.tint * look.tint;
      out[look.color] = (out[look.color] ?? 0) + w;
    }
    return out;
  }

  double strength(double minTint) => r.ingredients.fold(0.0, (sum, i) {
        final t = lookOf(i.ingredientId).tint;
        return t < minTint ? sum : sum + _mass(i.quantity) * t;
      });

  switch (a) {
    case DishArchetype.clearSoup:
      if (r.ingredients.any((i) => const {'milk', 'kefir'}.contains(i.ingredientId))) {
        return const Color(0xFFF3ECD8);
      }
      final s = (strength(1) / 1100).clamp(0.0, 1.0);
      return Color.lerp(_broth, _mix(pigments(1), _broth), s)!;
    case DishArchetype.creamSoup:
      return _mix(pigments(0.5), const Color(0xFFEAD9AC));
    case DishArchetype.porridge:
      // Cocoa turns the whole pot chocolate brown.
      if (r.ingredients.any((i) => i.ingredientId == 'cocoa')) return const Color(0xFF8A5434);
      final grain = _mix(pigments(0.8), const Color(0xFFE6D3A6));
      return Color.lerp(grain, const Color(0xFFF4EAD0), 0.45)!;
    case DishArchetype.drink:
      return Color.lerp(_mix(pigments(0.3), const Color(0xFFF2E6C4)), const Color(0xFFF6EFE0), 0.12)!;
    case DishArchetype.dip:
      return Color.lerp(_mix(pigments(0.4), const Color(0xFFE2C58C)), const Color(0xFFF1E2BC), 0.25)!;
    default:
      final s = (strength(2.5) / 700).clamp(0.0, 1.0);
      const neutral = Color(0xFFD9A754);
      return Color.lerp(neutral, _mix(pigments(2.5), neutral), s)!;
  }
}

/// Products big enough to be seen, the most visible first.
List<CoverPiece> _pieces(Recipe r) {
  final list = <(double, CoverPiece)>[];
  for (final i in r.ingredients) {
    final look = lookOf(i.ingredientId);
    if (look.shape == PieceShape.none) continue;
    var w = _mass(i.quantity);
    // Small but bright things are still noticed.
    if (look.shape == PieceShape.egg || look.shape == PieceShape.leaf) w *= 2;
    list.add((w, CoverPiece(i.ingredientId, look.color, look.accent, look.shape)));
  }
  // Ties are broken by id so the order never depends on the sort.
  list.sort((a, b) => a.$1 == b.$1 ? a.$2.id.compareTo(b.$2.id) : b.$1.compareTo(a.$1));
  return [for (final e in list.take(5)) e.$2];
}

List<Garnish> _garnish(Recipe r, DishArchetype a, Set<String> ids) {
  bool backed(String food) => productsBehind(food).any(ids.contains);
  final out = <Garnish>{
    if (ids.contains('dill')) Garnish.dill,
    if (ids.contains('parsley')) Garnish.parsley,
    if (ids.contains('spring_onion')) Garnish.springOnion,
    if (ids.contains('honey')) Garnish.honey,
    if (ids.contains('walnuts')) Garnish.nuts,
    if (ids.contains('raisins')) Garnish.raisins,
    if (ids.contains('sour_cream')) Garnish.sourCream,
    if (ids.contains('lemon')) Garnish.lemon,
    if (ids.contains('chili_flakes')) Garnish.chili,
    if (ids.contains('garlic')) Garnish.garlic,
  };
  switch (a) {
    case DishArchetype.creamSoup:
      if (backed('cream_swirl')) out.add(Garnish.creamSwirl);
      if (backed('bread')) out.add(Garnish.croutons);
    case DishArchetype.porridge:
      if (ids.contains('butter')) out.add(Garnish.butter);
      if (ids.contains('frozen_berries')) out.add(Garnish.berries);
    case DishArchetype.thickPancakes || DishArchetype.thinPancakes:
      if (ids.contains('frozen_berries')) out.add(Garnish.berries);
    case DishArchetype.pie || DishArchetype.casserole || DishArchetype.loaf:
      if (ids.contains('sugar') && r.categories.contains(RecipeCategory.desserts)) out.add(Garnish.sugar);
    case DishArchetype.dip:
      if (ids.contains('sunflower_oil')) out.add(Garnish.oil);
    case DishArchetype.dessert:
      if (ids.contains('cocoa')) out.add(Garnish.cocoa);
    default:
      break;
  }
  return out.toList();
}

/// The products each prop stands for; without one of them it is not drawn.
const propProducts = <CoverProp, Set<String>>{
  CoverProp.herb: {'parsley'},
  CoverProp.dill: {'dill'},
  CoverProp.garlic: {'garlic'},
  CoverProp.lemon: {'lemon'},
  CoverProp.berries: {'frozen_berries'},
  CoverProp.beans: {'canned_beans', 'chickpeas'},
  CoverProp.tomato: {'tomato'},
  CoverProp.mushroom: {'mushrooms'},
  CoverProp.bread: {'bread', 'toast_bread', 'baguette'},
};

CoverProp? _prop(DishArchetype a, Set<String> ids, int seed) {
  bool backed(CoverProp p) => propProducts[p]!.any(ids.contains);
  // A vegetable spread is eaten with bread.
  if (a == DishArchetype.dip && (ids.contains('zucchini') || ids.contains('eggplant')) && backed(CoverProp.bread)) {
    return CoverProp.bread;
  }
  // Beside a drink only what it is made of.
  if (a == DishArchetype.drink) {
    if (backed(CoverProp.berries)) return CoverProp.berries;
    return backed(CoverProp.lemon) ? CoverProp.lemon : null;
  }
  final found = [
    for (final p in const [
      CoverProp.berries,
      CoverProp.garlic,
      CoverProp.lemon,
      CoverProp.mushroom,
      CoverProp.tomato,
      CoverProp.beans,
      CoverProp.dill,
      CoverProp.herb,
    ])
      if (backed(p)) p,
  ];
  return found.isEmpty ? null : found[seed % found.length];
}

ClothTone _cloth(Recipe r) {
  final c = r.categories.toSet();
  if (c.contains(RecipeCategory.soups)) return ClothTone.ochre;
  if (c.contains(RecipeCategory.salads)) return ClothTone.green;
  if (c.contains(RecipeCategory.desserts)) return ClothTone.rose;
  if (c.contains(RecipeCategory.japanese) || c.contains(RecipeCategory.chinese) || c.contains(RecipeCategory.trends)) {
    return ClothTone.slate;
  }
  if (c.contains(RecipeCategory.breakfast)) return ClothTone.cream;
  return ClothTone.linen;
}

/// The cover of a dish. Deterministic: the same recipe gives the same result.
CoverSpec coverSpecFor(Recipe recipe) {
  final ids = {for (final i in recipe.ingredients) i.ingredientId};
  final seed = stableHash(recipe.id);
  final (archetype, plain) = _classify(recipe, ids);
  final variant = _refine(recipe, ids, archetype, plain);
  final pieces = _pieces(recipe);
  final base = _baseColor(recipe, archetype);
  var accent = pieces.map((p) => p.color).where((c) => c != base).firstOrNull;
  accent ??= Color.lerp(base, const Color(0xFF5A3218), 0.35)!;
  return CoverSpec(
    seed: seed,
    archetype: archetype,
    variant: variant,
    vessel: _vesselFor(recipe, archetype, variant),
    cloth: _cloth(recipe),
    base: base,
    accent: accent,
    pieces: List.unmodifiable(pieces),
    garnish: List.unmodifiable(_garnish(recipe, archetype, ids)),
    prop: _prop(archetype, ids, seed),
    ids: Set.unmodifiable(ids),
  );
}
