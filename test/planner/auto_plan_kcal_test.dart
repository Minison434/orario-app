import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/family/domain/family.dart';
import 'package:my_app/features/planner/data/auto_plan_provider.dart';

// The contract below is not implemented yet: autoPlanDailyKcal is added in phase 2.

FamilyMember _member(String id, MemberType type, int kcal) => FamilyMember(
      id: id,
      type: type,
      percent: type.defaultPercent,
      kcalGoal: kcal,
    );

void main() {
  group('autoPlanDailyKcal', () {
    test('the factor lowers adults and seniors only, children keep their goal', () {
      final members = [
        _member('a', MemberType.adult, 2000),
        _member('t', MemberType.teen, 2400),
        _member('c', MemberType.child, 1500),
        _member('y', MemberType.toddler, 1100),
        _member('s', MemberType.senior, 1800),
      ];
      expect(
        autoPlanDailyKcal(members: members, personalGoal: 2000, factor: 0.85),
        8230, // (2000 + 1800) * 0.85 + 2400 + 1500 + 1100
      );
    });

    test('without a family the personal goal times the factor', () {
      expect(
        autoPlanDailyKcal(members: const [], personalGoal: 2000, factor: 0.85),
        1700,
      );
    });

    test('never below 800 kcal', () {
      expect(
        autoPlanDailyKcal(members: const [], personalGoal: 800, factor: 0.85),
        800,
      );
    });
  });
}
