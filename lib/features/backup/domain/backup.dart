import 'dart:convert';

import '../../../core/storage/safe_prefs.dart';

/// How a preference is stored and what a backup file must hold for it.
enum BackupType { jsonList, jsonMap, string, stringList, integer }

/// One preference that goes into a backup. [isPrefix] means every key that
/// starts with [key] is backed up (for example one rating per recipe).
class BackupKey {
  const BackupKey(this.key, this.type, {this.isPrefix = false});

  final String key;
  final BackupType type;
  final bool isPrefix;
}

/// The ONE place with the list of backed-up preferences.
/// A new preference key = one new line here.
const backupKeys = <BackupKey>[
  BackupKey('own_recipes_v1', BackupType.jsonList),
  BackupKey('saved_recipes_v1', BackupType.jsonList),
  BackupKey('meal_plan_v1', BackupType.jsonList),
  BackupKey('meal_plan_archive_v1', BackupType.jsonList),
  BackupKey('family_v1', BackupType.jsonList),
  BackupKey('shopping_extras_v1', BackupType.jsonList),
  BackupKey('pantry_v1', BackupType.jsonList),
  BackupKey('recipe_collections_v1', BackupType.jsonMap),
  BackupKey('week_templates_v1', BackupType.jsonMap),
  BackupKey('food_prefs_v1', BackupType.jsonMap),
  BackupKey('portion_profile_v1', BackupType.jsonMap),
  BackupKey('shopping_checked_v1', BackupType.stringList),
  BackupKey('kcal_goal_v1', BackupType.integer),
  BackupKey('budget_base_kopecks', BackupType.integer),
  BackupKey('budget_day_kopecks', BackupType.integer),
  BackupKey('budget_week_kopecks', BackupType.integer),
  BackupKey('budget_month_kopecks', BackupType.integer),
  BackupKey('rating_', BackupType.integer, isPrefix: true),
  BackupKey('budget_base_period', BackupType.string),
  BackupKey('selected_chain_v1', BackupType.string),
  BackupKey('theme_mode_v1', BackupType.string),
];

/// Never written to a backup: device state, consent and the exact place of the
/// person. Sign-in tokens are not kept in SharedPreferences at all.
const excludedKeys = <String>{
  'user_location_v1', // exact place of the person
  'location_prompt_seen_v1', // device state
  'legal_accepted_version', // consent
  'legal_accepted_at', // consent
  'onboarding_done_v1', // device state
  'widget_shopping_v1', // derived copy of the list for the Android home-screen widget, rebuilt by the app
  'cooking_timers_v1', // device state: the alarms behind these timers exist on this phone only
};

/// The backup entry for [key], or null when the key is not backed up.
/// The corrupt slots of every jsonList/jsonMap key count as strings.
BackupKey? backupKeyFor(String key) {
  for (final k in backupKeys) {
    if (k.isPrefix ? key.startsWith(k.key) : key == k.key) return k;
  }
  for (final k in backupKeys) {
    if (k.type != BackupType.jsonList && k.type != BackupType.jsonMap) continue;
    if (corruptSlotKeys(k.key).contains(key)) return BackupKey(key, BackupType.string);
  }
  return null;
}

const backupFormat = 'orario-backup';
const backupVersion = 1;
const maxBackupLength = 10 * 1024 * 1024;

enum BackupError { notABackup, newerVersion, damaged, tooLarge }

class BackupException implements Exception {
  const BackupException(this.error);

  final BackupError error;

  @override
  String toString() => 'BackupException(${error.name})';
}

/// What a backup file holds, read without restoring anything.
class BackupPreview {
  const BackupPreview({required this.ownRecipes, required this.planDays, this.createdAt});

  final int ownRecipes;
  final int planDays;
  final DateTime? createdAt;
}

/// Parsed file: the creation time (if readable) and the known data only.
typedef _Parsed = ({DateTime? createdAt, Map<String, Object> data});

/// Reads and checks a backup file. Unknown keys are dropped; a known key of a
/// wrong type makes the whole file damaged.
Map<String, Object> parseBackup(String source) => _parse(source).data;

_Parsed _parse(String source) {
  if (source.length > maxBackupLength) throw const BackupException(BackupError.tooLarge);

  final Object? root;
  try {
    root = jsonDecode(source);
  } on FormatException {
    throw const BackupException(BackupError.notABackup);
  }
  if (root is! Map<String, dynamic>) throw const BackupException(BackupError.notABackup);
  if (root['format'] != backupFormat) throw const BackupException(BackupError.notABackup);
  final version = root['version'];
  if (version is! int) throw const BackupException(BackupError.notABackup);
  final rawData = root['data'];
  if (rawData is! Map<String, dynamic>) throw const BackupException(BackupError.notABackup);
  if (version > backupVersion) throw const BackupException(BackupError.newerVersion);
  if (version < 1) throw const BackupException(BackupError.damaged);

  final createdRaw = root['createdAt'];
  final createdAt = createdRaw is String ? DateTime.tryParse(createdRaw) : null;

  final data = <String, Object>{};
  for (final entry in rawData.entries) {
    final known = backupKeyFor(entry.key);
    if (known == null) continue; // unknown or excluded: ignored
    final value = entry.value;
    final Object? checked = _checkValue(known.type, value);
    if (checked == null) throw const BackupException(BackupError.damaged);
    data[entry.key] = checked;
  }
  return (createdAt: createdAt, data: data);
}

/// The value as it is stored on the device, or null when the type is wrong.
Object? _checkValue(BackupType type, Object? value) {
  switch (type) {
    case BackupType.jsonList:
      return value is String && isJsonShape(value, BackupType.jsonList) ? value : null;
    case BackupType.jsonMap:
      return value is String && isJsonShape(value, BackupType.jsonMap) ? value : null;
    case BackupType.string:
      return value is String ? value : null;
    case BackupType.stringList:
      if (value is! List) return null;
      if (!value.every((e) => e is String)) return null;
      return List<String>.from(value);
    case BackupType.integer:
      return value is int ? value : null;
  }
}

/// True when [raw] is JSON of the shape [type] expects (List or Map).
bool isJsonShape(String raw, BackupType type) {
  try {
    final decoded = jsonDecode(raw);
    return type == BackupType.jsonList ? decoded is List : decoded is Map;
  } catch (_) {
    return false;
  }
}

/// What the file holds, without restoring anything.
BackupPreview previewBackup(String source) {
  final parsed = _parse(source);
  final ownRaw = parsed.data['own_recipes_v1'];
  final ownRecipes = ownRaw is String ? (jsonDecode(ownRaw) as List).length : 0;

  final dates = <Object>{};
  for (final key in const ['meal_plan_v1', 'meal_plan_archive_v1']) {
    final raw = parsed.data[key];
    if (raw is! String) continue;
    for (final e in jsonDecode(raw) as List) {
      if (e is! Map) continue;
      final date = e['date'];
      if (date != null) dates.add(date);
    }
  }
  return BackupPreview(
    ownRecipes: ownRecipes,
    planDays: dates.length,
    createdAt: parsed.createdAt,
  );
}
