import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/safe_prefs.dart';
import '../../recipes/data/seed_repository.dart';
import '../domain/copy_week.dart' as domain;
import '../domain/entry_id.dart';
import '../domain/meal_plan.dart';
import '../domain/week_template.dart';
import 'planner_providers.dart';

const _templatesKey = 'week_templates_v1';
const _version = 1;

/// Stores the templates as JSON text. Contains only weekdays, recipe ids,
/// portion counts and names the person typed: no personal data.
String encodeWeekTemplates(List<WeekTemplate> templates) => jsonEncode({
      'version': _version,
      'templates': [
        for (final t in templates)
          {
            'id': t.id,
            'name': t.name,
            'dishes': [
              for (final d in t.dishes)
                {
                  'day': d.weekday,
                  'meal': d.meal.name,
                  'recipe': d.recipeId,
                  'portions': d.portions,
                  if (d.group != null) 'batch': d.group!,
                },
            ],
          },
      ],
    });

/// Reads the templates. Never throws: bad JSON or another version gives an
/// empty list; a broken template or dish is skipped and the others stay. At
/// most [maxWeekTemplates] entries are read.
List<WeekTemplate> decodeWeekTemplates(String? json) {
  if (json == null || json.isEmpty) return [];
  try {
    final root = jsonDecode(json);
    if (root is! Map<String, dynamic> || root['version'] != _version) return [];
    final list = root['templates'];
    if (list is! List) return [];
    final result = <WeekTemplate>[];
    final usedIds = <String>{};
    for (final raw in list.take(maxWeekTemplates)) {
      final t = _templateFromMap(raw);
      if (t == null || !usedIds.add(t.id)) continue;
      result.add(t);
    }
    return result;
  } catch (_) {
    return [];
  }
}

WeekTemplate? _templateFromMap(Object? raw) {
  if (raw is! Map<String, dynamic>) return null;
  final id = raw['id'];
  final name = raw['name'];
  final dishes = raw['dishes'];
  if (id is! String || !isValidEntryId(id)) return null;
  if (name is! String) return null;
  final cleanName = cleanTemplateName(name);
  if (cleanName == null || dishes is! List) return null;
  final parsed = <domain.WeekDish>[];
  for (final d in dishes) {
    final dish = _dishFromMap(d);
    if (dish != null) parsed.add(dish);
  }
  if (parsed.isEmpty) return null;
  return WeekTemplate(id: id, name: cleanName, dishes: parsed);
}

domain.WeekDish? _dishFromMap(Object? raw) {
  if (raw is! Map<String, dynamic>) return null;
  final day = raw['day'];
  final meal = _mealNamed(raw['meal']);
  final recipe = raw['recipe'];
  final portions = raw['portions'];
  final batch = raw['batch'];
  if (day is! int || day < 1 || day > 7) return null;
  if (meal == null) return null;
  if (recipe is! String || recipe.isEmpty) return null;
  if (portions is! int || portions < 1 || portions > 99) return null;
  if (batch != null && batch is! String) return null;
  return domain.WeekDish(
    weekday: day,
    meal: meal,
    recipeId: recipe,
    portions: portions,
    group: batch as String?,
  );
}

/// True when [json] decodes with no template or dish dropped.
bool isWeekTemplatesIntact(String json) {
  try {
    final root = jsonDecode(json);
    if (root is! Map<String, dynamic>) return false;
    final list = root['templates'];
    if (list is! List) return false;
    final decoded = decodeWeekTemplates(json);
    if (decoded.length != list.length) return false;
    for (var i = 0; i < list.length; i++) {
      final raw = list[i];
      if (raw is! Map<String, dynamic>) return false;
      final dishes = raw['dishes'];
      if (dishes is! List) return false;
      if (decoded[i].dishes.length != dishes.length) return false;
    }
    return true;
  } catch (_) {
    return false;
  }
}

MealType? _mealNamed(Object? name) {
  for (final m in MealType.values) {
    if (m.name == name) return m;
  }
  return null;
}

enum TemplateSaveError { badName, emptyWeek, tooMany }

class TemplateSaveResult {
  const TemplateSaveResult({this.template, this.error});

  final WeekTemplate? template;
  final TemplateSaveError? error;
}

/// The saved week templates of this device.
class WeekTemplatesNotifier extends AsyncNotifier<List<WeekTemplate>> {
  @override
  Future<List<WeekTemplate>> build() async {
    final prefs = await SharedPreferences.getInstance();
    return decodeWeekTemplates(
      await readSafe(prefs, _templatesKey, isWeekTemplatesIntact),
    );
  }

  List<WeekTemplate> get _items => [...?state.value];

  Future<void> _save(List<WeekTemplate> items) async {
    final prefs = await SharedPreferences.getInstance();
    await writeSafe(
      prefs,
      _templatesKey,
      encodeWeekTemplates(items),
      intact: isWeekTemplatesIntact,
    );
    state = AsyncData(items);
  }

  /// Saves the week of [day] under [name]. Checks in this order: name, empty
  /// week, count limit.
  Future<TemplateSaveResult> saveFromWeek(MealPlan plan, DateTime day, String name) async {
    await future;
    final cleanName = cleanTemplateName(name);
    if (cleanName == null) {
      return const TemplateSaveResult(error: TemplateSaveError.badName);
    }
    if (domain.weekDishesOf(plan, day).isEmpty) {
      return const TemplateSaveResult(error: TemplateSaveError.emptyWeek);
    }
    if (_items.length >= maxWeekTemplates) {
      return const TemplateSaveResult(error: TemplateSaveError.tooMany);
    }
    final template = templateFromWeek(plan, day, id: newEntryId(), name: cleanName);
    if (template == null) {
      return const TemplateSaveResult(error: TemplateSaveError.emptyWeek);
    }
    await _save([..._items, template]);
    return TemplateSaveResult(template: template);
  }

  /// False when the name is invalid or there is no such template.
  Future<bool> rename(String id, String name) async {
    await future;
    final cleanName = cleanTemplateName(name);
    if (cleanName == null) return false;
    final items = _items;
    if (!items.any((t) => t.id == id)) return false;
    await _save([for (final t in items) t.id == id ? t.copyWith(name: cleanName) : t]);
    return true;
  }

  Future<void> remove(String id) async {
    await future;
    await _save(_items.where((t) => t.id != id).toList());
  }
}

final weekTemplatesProvider =
    AsyncNotifierProvider<WeekTemplatesNotifier, List<WeekTemplate>>(WeekTemplatesNotifier.new);

/// Week copy and template actions. Every change goes through the plan
/// notifier, so it is saved once and respects the permission to edit.
class WeekActions {
  WeekActions(this._ref);

  final Ref _ref;

  Future<domain.WeekChange> copyWeek(
    DateTime source,
    DateTime target,
    domain.WeekCopyMode mode,
  ) async {
    final plan = _ref.read(mealPlanProvider).value;
    if (plan == null) throw StateError('The plan is not loaded');
    final change = domain.copyWeek(
      plan,
      source,
      target,
      mode,
      notBefore: _ref.read(todayProvider),
    );
    await _ref.read(mealPlanProvider.notifier).applyWeekChange(change);
    return change;
  }

  /// Puts a saved week into the week of [day]. Recipes that do not exist
  /// are skipped and counted in the result.
  Future<TemplateApplication> applyWeekTemplate(
    WeekTemplate template,
    DateTime day,
    domain.WeekCopyMode mode,
  ) async {
    final data = await _ref.read(seedDataProvider.future);
    final plan = _ref.read(mealPlanProvider).value;
    if (plan == null) throw StateError('The plan is not loaded');
    final recipes = data.recipesById;
    final result = applyTemplate(
      plan,
      template,
      day,
      mode,
      hasRecipe: recipes.containsKey,
      notBefore: _ref.read(todayProvider),
    );
    await _ref.read(mealPlanProvider.notifier).applyWeekChange(result.change);
    return result;
  }

  Future<void> undo(domain.WeekChange change) =>
      _ref.read(mealPlanProvider.notifier).undoWeekChange(change);
}

final weekActionsProvider = Provider<WeekActions>(WeekActions.new);
