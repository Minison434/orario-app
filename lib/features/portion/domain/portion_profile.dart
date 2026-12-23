const int minPortionPercent = 50;
const int maxPortionPercent = 200;

/// Represents a category of dish with a standard portion amount.
enum DishGroup {
  potatoCutlet(310),
  soup(350),
  pasta(200),
  porridge(250),
  salad(200);

  final int standardAmount;
  const DishGroup(this.standardAmount);
}

/// Represents a profile of portion percentages for different dish groups.
class PortionProfile {
  final Map<DishGroup, int> _percents;

  /// Creates a profile where every group is 100 percent.
  const PortionProfile() : _percents = const {};

  /// Internal constructor for creating new profiles.
  const PortionProfile._(this._percents);

  /// Returns the percentage for a specific dish group, defaulting to 100.
  int percentFor(DishGroup g) {
    return _percents[g] ?? 100;
  }

  /// Returns a new profile with the specified percentage for a dish group.
  PortionProfile withPercent(DishGroup g, int percent) {
    final clamped = percent.clamp(minPortionPercent, maxPortionPercent);
    final newMap = Map<DishGroup, int>.from(_percents);
    newMap[g] = clamped;
    return PortionProfile._(newMap);
  }

  /// True when at least one group differs from the standard 100 percent.
  bool get isCustom => DishGroup.values.any((g) => percentFor(g) != 100);

  /// Returns the mean of all group percentages rounded to the nearest integer.
  int get average {
    double sum = 0;
    for (final g in DishGroup.values) {
      sum += percentFor(g);
    }
    return (sum / DishGroup.values.length).round();
  }

  /// Returns the calculated grams for a dish group based on its percentage.
  int gramsFor(DishGroup g) {
    final percent = percentFor(g);
    return ((g.standardAmount * percent) / 100).round();
  }

  /// Calculates the percentage for a dish group based on a gram amount.
  static int percentFromGrams(DishGroup g, int grams) {
    final percent = (grams * 100 / g.standardAmount).round();
    return percent.clamp(minPortionPercent, maxPortionPercent);
  }

  /// Converts the profile to a JSON map.
  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{'v': 1, 'percent': <String, int>{}};
    for (final g in DishGroup.values) {
      map['percent'][g.name] = percentFor(g);
    }
    return map;
  }

  /// Creates a profile from a JSON map.
  factory PortionProfile.fromJson(Map<String, dynamic> json) {
    final percentData = json['percent'];
    if (percentData == null || percentData is! Map) {
      return const PortionProfile();
    }

    final newMap = <DishGroup, int>{};
    for (final entry in percentData.entries) {
      final key = entry.key;
      final value = entry.value;
      if (key is! String) continue;

      try {
        final group = DishGroup.values.firstWhere((e) => e.name == key);
        if (value is int) {
          newMap[group] = value.clamp(minPortionPercent, maxPortionPercent);
        } else if (value is double && value == value.toInt()) {
          newMap[group] = value.toInt().clamp(minPortionPercent, maxPortionPercent);
        }
      } catch (_) {
        // Ignore unknown group names
      }
    }
    return PortionProfile._(newMap);
  }
}

/// How many steps the portion slider has.
const int portionLevelCount = 10;

/// The percent of slider step [level] (0..9): 50, 67, 83, 100, ... 200.
int portionPercentForLevel(int level) {
  final l = level.clamp(0, portionLevelCount - 1);
  return (minPortionPercent + l * (maxPortionPercent - minPortionPercent) / (portionLevelCount - 1)).round();
}

/// The slider step that is nearest to [percent].
int portionLevelForPercent(int percent) {
  var best = 0;
  for (var l = 1; l < portionLevelCount; l++) {
    if ((portionPercentForLevel(l) - percent).abs() < (portionPercentForLevel(best) - percent).abs()) best = l;
  }
  return best;
}
