import '../../../core/money/money.dart';
import 'recipe.dart';

/// Quick filters of the recipe list. A filter that is null or false is off.
class QuickFilters {
  const QuickFilters({
    this.maxMinutes,
    this.maxServingPrice,
    this.highProtein = false,
    this.ownOnly = false,
    this.savedOnly = false,
  });

  /// Cooking time limit in minutes (inclusive).
  final int? maxMinutes;

  /// Price per serving limit (inclusive).
  final Money? maxServingPrice;

  final bool highProtein;

  /// Only recipes written by the person.
  final bool ownOnly;

  /// Only recipes the person saved.
  final bool savedOnly;

  bool get isEmpty =>
      maxMinutes == null &&
      maxServingPrice == null &&
      !highProtein &&
      !ownOnly &&
      !savedOnly;
}

/// Recipes passing every enabled filter (AND), in the input order.
/// [servingPrice] gives the price per serving; a null price (unknown, or no callback)
/// fails the price filter. [isHighProtein] is needed for the protein filter: without it,
/// no recipe passes that filter. [savedIds] holds the ids of saved recipes.
List<Recipe> applyQuickFilters(
  List<Recipe> recipes,
  QuickFilters filters, {
  Money? Function(Recipe)? servingPrice,
  bool Function(Recipe)? isHighProtein,
  Set<String> savedIds = const {},
}) {
  bool passes(Recipe r) {
    final minutes = filters.maxMinutes;
    if (minutes != null && r.minutes > minutes) return false;

    final maxPrice = filters.maxServingPrice;
    if (maxPrice != null) {
      final price = servingPrice?.call(r);
      if (price == null || price.compareTo(maxPrice) > 0) return false;
    }

    if (filters.highProtein) {
      if (isHighProtein == null || !isHighProtein(r)) return false;
    }

    if (filters.ownOnly && !r.isOwn) return false;
    if (filters.savedOnly && !savedIds.contains(r.id)) return false;
    return true;
  }

  return [
    for (final r in recipes)
      if (passes(r)) r,
  ];
}
