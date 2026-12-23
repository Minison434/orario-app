import 'copy_week.dart';
import 'meal_plan.dart';

/// Most saved week templates.
const maxWeekTemplates = 20;

/// Longest template name, in characters (runes), after cleaning.
const maxTemplateNameLength = 40;

/// A saved week: its dishes by weekday, to be put into any week later.
class WeekTemplate {
  const WeekTemplate({required this.id, required this.name, required this.dishes});

  final String id;
  final String name;
  final List<WeekDish> dishes;

  WeekTemplate copyWith({String? name}) =>
      WeekTemplate(id: id, name: name ?? this.name, dishes: dishes);
}

/// Trims the name and collapses every whitespace run (also newlines) to one
/// space. Null when the result is empty or longer than [maxTemplateNameLength].
/// Nothing is cut off silently.
String? cleanTemplateName(String raw) {
  final name = raw.replaceAll(RegExp(r'\s+', unicode: true), ' ').trim();
  if (name.isEmpty || name.runes.length > maxTemplateNameLength) return null;
  return name;
}

/// The dishes of the week that contains [day] as a template. Group ids are
/// renumbered '1', '2', ... by first appearance; a group with one dish in the
/// week gets no group. Null when the name is invalid or the week is empty.
WeekTemplate? templateFromWeek(
  MealPlan plan,
  DateTime day, {
  required String id,
  required String name,
}) {
  final cleanName = cleanTemplateName(name);
  if (cleanName == null) return null;
  final dishes = weekDishesOf(plan, day);
  if (dishes.isEmpty) return null;

  final sizes = <String, int>{};
  for (final d in dishes) {
    final g = d.group;
    if (g != null) sizes.update(g, (n) => n + 1, ifAbsent: () => 1);
  }
  // Only groups with two or more dishes keep a group; they are numbered in order.
  final numbers = <String, String>{};
  final renumbered = [
    for (final d in dishes)
      WeekDish(
        weekday: d.weekday,
        meal: d.meal,
        recipeId: d.recipeId,
        portions: d.portions,
        group: _renumber(d.group, sizes, numbers),
      ),
  ];
  return WeekTemplate(id: id, name: cleanName, dishes: renumbered);
}

String? _renumber(String? group, Map<String, int> sizes, Map<String, String> numbers) {
  if (group == null || (sizes[group] ?? 0) < 2) return null;
  return numbers.putIfAbsent(group, () => '${numbers.length + 1}');
}

/// What applying a template did: the change, and the recipes that do not
/// exist on this device (their dishes were skipped).
class TemplateApplication {
  const TemplateApplication({required this.change, this.missingRecipeIds = const {}});

  final WeekChange change;
  final Set<String> missingRecipeIds;

  int get missingRecipes => missingRecipeIds.length;
}

/// Puts [template] into the week of [day]. Dishes whose recipe is missing
/// (see [hasRecipe]) are skipped and reported. When nothing is left to put,
/// the change is empty, even in replace mode.
TemplateApplication applyTemplate(
  MealPlan plan,
  WeekTemplate template,
  DateTime day,
  WeekCopyMode mode, {
  required bool Function(String recipeId) hasRecipe,
  DateTime? notBefore,
}) {
  final missing = <String>{};
  final remaining = <WeekDish>[];
  for (final dish in template.dishes) {
    if (hasRecipe(dish.recipeId)) {
      remaining.add(dish);
    } else {
      missing.add(dish.recipeId);
    }
  }
  return TemplateApplication(
    change: placeDishes(plan, day, remaining, mode, notBefore: notBefore),
    missingRecipeIds: missing,
  );
}
