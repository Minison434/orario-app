import 'dart:convert';

import '../domain/entry_id.dart';
import '../domain/meal_plan.dart';

String _dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Stores the plan as JSON text. Contains only dates, recipe ids and
/// portion counts: no personal data.
String encodePlan(List<PlanEntry> entries) => jsonEncode([
      for (final e in entries) {'id': e.id, ...planEntryToMap(e)},
    ]);

/// The fields of one entry without its id (a shared plan keeps the id as the
/// document name). The same shape that firestore.rules accepts.
Map<String, Object> planEntryToMap(PlanEntry e) => {
      'date': _dateKey(e.date),
      'meal': e.meal.name,
      'recipe': e.recipeId,
      'portions': e.portions,
      if (e.batchId != null) 'batch': e.batchId!,
    };

final _dateShape = RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$');

/// Reads one shared entry; null if anything is off (someone else may have
/// written it, so nothing is trusted).
PlanEntry? planEntryFromMap(String id, Map<String, dynamic> m) {
  try {
    if (!isValidEntryId(id)) return null;
    final date = m['date'];
    final portions = m['portions'];
    final recipe = m['recipe'];
    final batch = m['batch'];
    if (date is! String || !_dateShape.hasMatch(date)) return null;
    if (portions is! int || portions < 1 || portions > 99) return null;
    if (recipe is! String || recipe.isEmpty || (batch != null && batch is! String)) return null;
    return PlanEntry(
      date: DateTime.parse('${date}T00:00:00Z'),
      meal: MealType.values.byName(m['meal'] as String),
      recipeId: recipe,
      portions: portions,
      batchId: batch as String?,
      id: id,
    );
  } catch (_) {
    return null;
  }
}

/// True only when every stored entry can be read back (nothing would be lost).
bool isPlanIntact(String raw) {
  try {
    final list = jsonDecode(raw);
    return list is List && decodePlan(raw).length == list.length;
  } catch (_) {
    return false;
  }
}

/// Reads the plan; broken or unknown entries are skipped.
List<PlanEntry> decodePlan(String? json) {
  if (json == null || json.isEmpty) return [];
  try {
    final list = jsonDecode(json) as List<dynamic>;
    final result = <PlanEntry>[];
    // Ids already given, and how many identical old entries were met.
    final usedIds = <String>{};
    final seenContent = <String, int>{};
    for (final raw in list) {
      try {
        final m = raw as Map<String, dynamic>;
        final date = DateTime.parse('${m['date']}T00:00:00Z');
        final meal = MealType.values.byName(m['meal'] as String);
        final portions = m['portions'] as int;
        if (portions < 1 || portions > 99) continue;
        final recipeId = m['recipe'] as String;
        final batchId = m['batch'] as String?;
        // Entries saved before ids existed get the same id on every load.
        final content = '${_dateKey(date)}|${meal.name}|$recipeId|${batchId ?? ''}';
        final occurrence = seenContent.update(content, (n) => n + 1, ifAbsent: () => 0);
        final stored = m['id'] as String?;
        var id = isValidEntryId(stored) ? stored! : legacyEntryId(content, occurrence);
        if (!usedIds.add(id)) {
          // Two entries with one id (damaged data): the later one gets a new id.
          id = newEntryId();
          usedIds.add(id);
        }
        result.add(PlanEntry(
          date: date,
          meal: meal,
          recipeId: recipeId,
          portions: portions,
          batchId: batchId,
          id: id,
        ));
      } catch (_) {
        continue;
      }
    }
    return result;
  } catch (_) {
    return [];
  }
}
