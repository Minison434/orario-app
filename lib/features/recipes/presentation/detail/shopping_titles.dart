import 'package:my_app/features/shopping/domain/extra_items.dart';

/// Longest recipe title kept in the mark.
const _maxMarkTitle = 24;

/// Same cleaning as cleanExtraTitle, without the length limit.
String _normalize(String raw) =>
    raw.replaceAll(RegExp(r'[\u0000-\u001F\u007F]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

/// Cuts [text] to at most [max] chars, ending with an ellipsis when cut.
String _cut(String text, int max) => text.length <= max ? text : '${text.substring(0, max - 1).trimRight()}…';

/// Suffix that marks an item as coming from a recipe, e.g. " · Борщ".
String recipeShoppingMark(String recipeTitle) => ' · ${_cut(_normalize(recipeTitle), _maxMarkTitle)}';

/// Title stored for a recipe ingredient: "name, quantity · recipe".
/// Result is at most [maxExtraTitle] chars; the name is shortened first, the mark stays whole.
String recipeShoppingTitle({required String name, required String quantity, required String recipeTitle}) {
  final mark = recipeShoppingMark(recipeTitle);
  final cleanName = _normalize(name);
  final cleanQuantity = _normalize(quantity);
  final full = '$cleanName, $cleanQuantity$mark';
  if (full.length <= maxExtraTitle) return full;

  final nameBudget = maxExtraTitle - ', '.length - cleanQuantity.length - mark.length;
  if (nameBudget >= 1) return '${_cut(cleanName, nameBudget)}, $cleanQuantity$mark';

  // Last resort: the quantity alone does not fit; cut the head, keep the mark.
  final body = '$cleanName, $cleanQuantity';
  final bodyBudget = maxExtraTitle - mark.length;
  return '…${body.substring(body.length - (bodyBudget - 1))}$mark';
}

/// Items that came from this recipe (their title ends with its mark).
List<ExtraItem> recipeShoppingItems(List<ExtraItem> all, String recipeTitle) {
  final mark = recipeShoppingMark(recipeTitle);
  return [for (final item in all) if (item.title.endsWith(mark)) item];
}

enum ShoppingPlan { add, alreadyThere, differs, full }

/// What happens when the ingredients of a recipe are added to the shopping list.
ShoppingPlan planShoppingAdd(List<ExtraItem> current, String recipeTitle, List<String> titles) {
  final existing = recipeShoppingItems(current, recipeTitle);
  if (existing.isNotEmpty) {
    final existingTitles = existing.map((i) => i.title).toSet();
    final newTitles = titles.toSet();
    final same = existingTitles.length == newTitles.length && existingTitles.containsAll(newTitles);
    return same ? ShoppingPlan.alreadyThere : ShoppingPlan.differs;
  }
  if (current.length + titles.length > maxExtraItems) return ShoppingPlan.full;
  return ShoppingPlan.add;
}
