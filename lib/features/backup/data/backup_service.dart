import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/safe_prefs.dart';
import '../../collections/domain/recipe_collection.dart';
import '../../family/domain/family.dart';
import '../../own_recipes/domain/own_recipe.dart';
import '../../planner/data/plan_codec.dart';
import '../../planner/data/week_templates_provider.dart';
import '../../planner/domain/meal_plan.dart';
import '../../portion/data/portion_providers.dart';
import '../../preferences/data/preferences_providers.dart';
import '../../saved/data/saved_recipes.dart';
import '../../shopping/domain/extra_items.dart';
import '../domain/backup.dart';

const _archiveKey = 'meal_plan_archive_v1';

/// Each JSON key of a backup with the check the app uses when it reads that key.
final Map<String, bool Function(String raw)> _readChecks = {
  'own_recipes_v1': (raw) => !readOwnRecipes(raw).damaged,
  'meal_plan_v1': isPlanIntact,
  'meal_plan_archive_v1': isPlanIntact,
  'family_v1': isFamilyIntact,
  'shopping_extras_v1': isExtrasIntact,
  'saved_recipes_v1': isSavedIntact,
  'recipe_collections_v1': isCollectionsIntact,
  'week_templates_v1': isWeekTemplatesIntact,
  'food_prefs_v1': isPrefsIntact,
  'portion_profile_v1': isPortionIntact,
};

/// A check that throws counts as not readable.
bool _readable(bool Function(String raw) check, String raw) {
  try {
    return check(raw);
  } catch (_) {
    return false;
  }
}

/// True when some key of the backup file is not fully readable on the device (the file is still restorable).
bool backupHasUnreadable(String source) {
  for (final entry in parseBackup(source).entries) {
    final check = _readChecks[entry.key];
    final value = entry.value;
    if (check == null || value is! String) continue;
    if (!_readable(check, value)) return true;
  }
  return false;
}

/// Creates and restores the backup file (see [backupKeys]).
class BackupService {
  const BackupService({this.clock});

  final DateTime Function()? clock;

  /// The whole backup as JSON text. Nothing is changed on the device.
  Future<String> create() async {
    final prefs = await SharedPreferences.getInstance();
    final now = (clock ?? DateTime.now)();
    final data = <String, Object>{};
    final damaged = <String, String>{}; // main key -> damaged raw value

    // Real values first, so a damaged main value never takes a slot in use.
    for (final key in prefs.getKeys()) {
      final bk = backupKeyFor(key);
      if (bk == null) continue;
      final value = prefs.get(key);
      if (value == null) continue;
      switch (bk.type) {
        case BackupType.jsonList:
        case BackupType.jsonMap:
          if (value is! String) break;
          if (isJsonShape(value, bk.type)) {
            data[key] = value;
          } else {
            damaged[key] = value;
          }
        case BackupType.string:
          if (value is String) data[key] = value;
        case BackupType.stringList:
          if (value is List) data[key] = value.map((e) => e.toString()).toList();
        case BackupType.integer:
          if (value is int) data[key] = value;
      }
    }

    // A damaged main value goes into the first free corrupt slot.
    for (final entry in damaged.entries) {
      final raw = entry.value;
      if (data.containsValue(raw)) continue; // already kept by a slot
      for (final slot in corruptSlotKeys(entry.key)) {
        if (!data.containsKey(slot)) {
          data[slot] = raw;
          break;
        }
      }
    }

    return jsonEncode({
      'format': backupFormat,
      'version': backupVersion,
      'createdAt': now.toUtc().toIso8601String(),
      'data': data,
    });
  }

  /// Writes the values of [source]. Nothing is written when the file is
  /// refused. Keys absent from the file are kept as they are.
  Future<void> restore(String source) async {
    final data = parseBackup(source);
    final prefs = await SharedPreferences.getInstance();

    final slotKeys = {
      for (final k in backupKeys)
        if (k.type == BackupType.jsonList || k.type == BackupType.jsonMap)
          ...corruptSlotKeys(k.key),
    };

    // Previous values of every key this restore may touch, for rollback.
    final touched = <String>{};
    for (final key in data.keys) {
      touched.add(key);
      if (slotKeys.contains(key)) continue;
      final bk = backupKeyFor(key);
      if (bk != null && (bk.type == BackupType.jsonList || bk.type == BackupType.jsonMap)) {
        touched.addAll(corruptSlotKeys(key));
      }
    }
    final before = <String, Object?>{
      for (final k in touched)
        k: () {
          final v = prefs.get(k);
          return v is List ? v.cast<String>().toList() : v;
        }(),
    };

    try {
      // A key whose file value is not fully readable: the device value is kept first, even when intact.
      for (final entry in data.entries) {
        final check = _readChecks[entry.key];
        final value = entry.value;
        if (check == null || value is! String || _readable(check, value)) continue;
        await keepDamaged(prefs, entry.key, (_) => false);
      }
      for (final entry in data.entries) {
        final key = entry.key;
        final value = entry.value;
        if (slotKeys.contains(key)) {
          // A corrupt slot is only filled when it is empty.
          if (prefs.get(key) != null) continue;
          await _write(prefs, key, value);
          continue;
        }
        final bk = backupKeyFor(key)!;
        if (bk.type == BackupType.jsonList || bk.type == BackupType.jsonMap) {
          final type = bk.type;
          await keepDamaged(prefs, key, (raw) => isJsonShape(raw, type));
          if (key == _archiveKey && value is String) {
            final deviceRaw = prefs.getString(key);
            if (deviceRaw == null) {
              await _write(prefs, key, value);
            } else {
              await _write(prefs, key, _mergeArchive(deviceRaw, value));
            }
            continue;
          }
        }
        await _write(prefs, key, value);
      }
    } catch (_) {
      await _rollback(prefs, before);
      rethrow;
    }
  }

  /// Device archive entries plus file entries; the file entry wins by id.
  String _mergeArchive(String deviceRaw, String fileRaw) {
    final merged = <String, PlanEntry>{};
    for (final e in decodePlan(deviceRaw)) {
      merged[e.id] = e;
    }
    for (final e in decodePlan(fileRaw)) {
      merged[e.id] = e;
    }
    return encodePlan(merged.values.toList());
  }

  Future<void> _write(SharedPreferences prefs, String key, Object value) {
    if (value is String) return checkWrite(key, prefs.setString(key, value));
    if (value is int) return checkWrite(key, prefs.setInt(key, value));
    if (value is List<String>) return checkWrite(key, prefs.setStringList(key, value));
    throw StorageWriteException(key);
  }

  Future<void> _rollback(SharedPreferences prefs, Map<String, Object?> before) async {
    for (final entry in before.entries) {
      try {
        final old = entry.value;
        if (old == null) {
          await prefs.remove(entry.key);
        } else if (old is String) {
          await prefs.setString(entry.key, old);
        } else if (old is int) {
          await prefs.setInt(entry.key, old);
        } else if (old is List) {
          await prefs.setStringList(entry.key, old.cast<String>().toList());
        } else if (old is double) {
          await prefs.setDouble(entry.key, old);
        } else if (old is bool) {
          await prefs.setBool(entry.key, old);
        }
      } catch (_) {
        // Best effort: the original write error is rethrown.
      }
    }
  }
}

final backupServiceProvider = Provider<BackupService>((ref) => const BackupService());
