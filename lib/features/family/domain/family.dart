import 'dart:convert';

import '../../portion/domain/portion_profile.dart';

/// Who the family members are, by kind. A kind sets the usual share of a
/// standard portion and the daily calories; both can be changed per person.
/// These are everyday guides, not medical advice.
enum MemberType {
  adult(100, 2000),
  teen(100, 2400),
  child(60, 1500),
  toddler(40, 1100),
  senior(85, 1800);

  const MemberType(this.defaultPercent, this.defaultKcal);

  /// Share of a standard (adult) portion the person usually eats, in percent.
  final int defaultPercent;

  /// Daily energy goal, kcal.
  final int defaultKcal;
}

const minMemberPercent = 20;
const maxMemberPercent = 150;
const minMemberKcal = 800;
const maxMemberKcal = 6000;

class FamilyMember {
  const FamilyMember({
    required this.id,
    required this.type,
    required this.percent,
    required this.kcalGoal,
    this.name = '',
    this.isSelf = false,
  });

  /// A member with the usual values of [type].
  factory FamilyMember.of(String id, MemberType type, {String name = ''}) => FamilyMember(
        id: id,
        type: type,
        percent: type.defaultPercent,
        kcalGoal: type.defaultKcal,
        name: name,
      );

  final String id;
  final MemberType type;

  /// Optional, at most [maxNameLength] characters; stays on the device.
  final String name;
  final int percent;
  final int kcalGoal;

  /// True for the person who uses the app; their share comes from the personal
  /// portion profile. At most one member is marked.
  final bool isSelf;

  static const maxNameLength = 20;

  FamilyMember copyWith({MemberType? type, String? name, int? percent, int? kcalGoal, bool? isSelf}) =>
      FamilyMember(
        id: id,
        type: type ?? this.type,
        name: name ?? this.name,
        percent: percent ?? this.percent,
        kcalGoal: kcalGoal ?? this.kcalGoal,
        isSelf: isSelf ?? this.isSelf,
      );
}

/// Numbers that follow from the list of members.
class FamilySummary {
  const FamilySummary(this.members, {this.profile = const PortionProfile()});

  final List<FamilyMember> members;

  /// The personal portion profile of the user (the member marked "me").
  final PortionProfile profile;

  bool get isEmpty => members.isEmpty;
  int get count => members.length;

  /// The share of [m] for a dish of [group], in percent. The member marked "me"
  /// takes it from the personal profile (the average without a group), but only
  /// when the profile has been set; everybody else keeps the own percent.
  int percentOf(FamilyMember m, [DishGroup? group]) {
    if (!m.isSelf || !profile.isCustom) return m.percent;
    return group == null ? profile.average : profile.percentFor(group);
  }

  /// Standard portions in one meal for everybody, for a dish of [group].
  double portionUnitsFor(DishGroup? group) => members.fold<double>(0, (s, m) => s + percentOf(m, group)) / 100;

  /// Standard portions in one meal for everybody: the sum of the shares.
  double get portionUnits => portionUnitsFor(null);

  /// Portions to plan for a dish of [group]: the shares rounded up (2.6 becomes
  /// 3), at least 1. Without a family and without a custom profile it is 1 (one
  /// portion). Without a family but with a custom profile, the one person eats
  /// by the profile share, rounded up, at least 1.
  int defaultPortionsFor(DishGroup? group) {
    if (isEmpty) {
      if (!profile.isCustom) return 1;
      final p = group == null ? profile.average : profile.percentFor(group);
      return (p / 100 - 0.0001).ceil().clamp(1, 99);
    }
    return (portionUnitsFor(group) - 0.0001).ceil().clamp(1, 99);
  }

  /// Portions to plan for a dish without a group.
  int get defaultPortions => defaultPortionsFor(null);

  /// The daily calorie goal of everybody together.
  int get totalKcalGoal => members.fold(0, (s, m) => s + m.kcalGoal);

  /// Calories of one person's share when [totalKcal] is eaten by the family.
  int kcalOf(FamilyMember m, int totalKcal, [DishGroup? group]) =>
      isEmpty ? 0 : (totalKcal * percentOf(m, group) / (portionUnitsFor(group) * 100)).round();
}

/// Saved as JSON on the device only.
String encodeFamily(List<FamilyMember> members) => jsonEncode([
      for (final m in members)
        {
          'id': m.id,
          'type': m.type.name,
          if (m.name.isNotEmpty) 'name': m.name,
          'percent': m.percent,
          'kcal': m.kcalGoal,
          if (m.isSelf) 'self': true,
        },
    ]);

/// True only when every stored member can be read back (nothing would be lost).
bool isFamilyIntact(String raw) {
  try {
    final list = jsonDecode(raw);
    return list is List && decodeFamily(raw).length == list.length;
  } catch (_) {
    return false;
  }
}

/// Reads the family; a broken entry is skipped, values are kept in range.
List<FamilyMember> decodeFamily(String? json) {
  if (json == null || json.isEmpty) return [];
  try {
    final result = <FamilyMember>[];
    for (final raw in jsonDecode(json) as List<dynamic>) {
      try {
        final m = raw as Map<String, dynamic>;
        final type = MemberType.values.byName(m['type'] as String);
        var name = (m['name'] as String?) ?? '';
        if (name.length > FamilyMember.maxNameLength) name = name.substring(0, FamilyMember.maxNameLength);
        result.add(FamilyMember(
          id: m['id'] as String,
          type: type,
          name: name,
          percent: (m['percent'] as int).clamp(minMemberPercent, maxMemberPercent),
          kcalGoal: (m['kcal'] as int).clamp(minMemberKcal, maxMemberKcal),
          isSelf: m['self'] == true && !result.any((x) => x.isSelf),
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
