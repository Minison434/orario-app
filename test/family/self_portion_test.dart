import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/family/data/family_providers.dart';
import 'package:my_app/features/family/domain/family.dart';
import 'package:my_app/features/portion/data/portion_providers.dart';
import 'package:my_app/features/portion/domain/portion_profile.dart';
import 'package:shared_preferences/shared_preferences.dart';

FamilyMember _adult({bool self = false}) =>
    FamilyMember.of('a', MemberType.adult).copyWith(isSelf: self);
final _child = FamilyMember.of('c', MemberType.child); // 60 percent

PortionProfile _soup(int percent) => const PortionProfile().withPercent(DishGroup.soup, percent);

void main() {
  group('PortionProfile.isCustom', () {
    test('false for the standard profile, true after any change', () {
      expect(const PortionProfile().isCustom, isFalse);
      expect(_soup(150).isCustom, isTrue);
      expect(_soup(100).isCustom, isFalse);
    });
  });

  group('percentOf', () {
    test('the member marked "me" takes the profile percent of the dish group', () {
      final s = FamilySummary([_adult(self: true)], profile: _soup(150));
      expect(s.percentOf(s.members.first, DishGroup.soup), 150);
      expect(s.percentOf(s.members.first, DishGroup.pasta), 100);
    });

    test('without a group the average of the profile is used', () {
      final s = FamilySummary([_adult(self: true)], profile: _soup(150));
      expect(s.percentOf(s.members.first), 110); // (150 + 4 * 100) / 5
    });

    test('an untouched profile changes nothing', () {
      final senior = FamilyMember.of('s', MemberType.senior).copyWith(isSelf: true); // 85 percent
      final s = FamilySummary([senior]);
      expect(s.percentOf(senior, DishGroup.soup), 85);
    });

    test('other members keep their own percent', () {
      final s = FamilySummary([_adult(self: true), _child], profile: _soup(150));
      expect(s.percentOf(_child, DishGroup.soup), 60);
    });
  });

  group('portions to plan', () {
    test('with a family: the shares of the dish group rounded up', () {
      final s = FamilySummary([_adult(self: true), _child], profile: _soup(150));
      expect(s.portionUnitsFor(DishGroup.soup), closeTo(2.1, 1e-9));
      expect(s.defaultPortionsFor(DishGroup.soup), 3);
      expect(s.defaultPortionsFor(DishGroup.pasta), 2); // 1.0 + 0.6 = 1.6
    });

    test('without a profile the result is as before', () {
      final s = FamilySummary([_adult(self: true), _child]);
      expect(s.defaultPortions, 2);
      expect(s.defaultPortionsFor(DishGroup.soup), 2);
    });

    test('without a family: 1 portion, or by the profile when it is set', () {
      // No profile: one portion.
      expect(const FamilySummary([]).defaultPortionsFor(DishGroup.soup), 1);
      // Profile 50% soup: ceil(0.5) = 1.
      expect(FamilySummary(const [], profile: _soup(50)).defaultPortionsFor(DishGroup.soup), 1);
      // Profile 150% soup: ceil(1.5) = 2.
      expect(FamilySummary(const [], profile: _soup(150)).defaultPortionsFor(DishGroup.soup), 2);
      // Profile 150% soup, pasta stays at 100%: ceil(1.0) = 1.
      expect(FamilySummary(const [], profile: _soup(150)).defaultPortionsFor(DishGroup.pasta), 1);
    });

    test('calorie shares of the family add up to the total', () {
      final s = FamilySummary([_adult(self: true), _child], profile: _soup(150));
      final shares = [for (final m in s.members) s.kcalOf(m, 1000, DishGroup.soup)];
      expect(shares.reduce((a, b) => a + b), closeTo(1000, 1));
      expect(shares.first, greaterThan(shares.last));
    });
  });

  group('saving', () {
    test('the "me" mark survives a save and load', () {
      final back = decodeFamily(encodeFamily([_adult(self: true), _child]));
      expect(back.first.isSelf, isTrue);
      expect(back.last.isSelf, isFalse);
    });

    test('only the first mark is kept when the data has several', () {
      final back = decodeFamily('[{"id":"a","type":"adult","percent":100,"kcal":2000,"self":true},'
          '{"id":"b","type":"adult","percent":100,"kcal":2000,"self":true}]');
      expect([for (final m in back) m.isSelf], [true, false]);
    });

    test('old data without the mark loads as nobody', () {
      final back = decodeFamily('[{"id":"a","type":"adult","percent":100,"kcal":2000}]');
      expect(back.single.isSelf, isFalse);
    });
  });

  group('FamilyNotifier', () {
    test('marking a member as "me" clears the mark of the others', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(familyProvider.future);
      final n = container.read(familyProvider.notifier);
      await n.add(FamilyMember.of('a', MemberType.adult).copyWith(isSelf: true));
      await n.add(FamilyMember.of('b', MemberType.adult).copyWith(isSelf: true));
      final members = container.read(familyProvider).value!;
      expect([for (final m in members) m.isSelf], [false, true]);
      await n.change(members.first.copyWith(isSelf: true));
      expect([for (final m in container.read(familyProvider).value!) m.isSelf], [true, false]);
    });

    test('the summary uses the saved profile', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(familyProvider.future);
      await container.read(portionProfileProvider.future);
      await container.read(familyProvider.notifier).add(FamilyMember.of('a', MemberType.adult).copyWith(isSelf: true));
      await container.read(portionProfileProvider.notifier).setPercent(DishGroup.soup, 150);
      final s = container.read(familySummaryProvider);
      expect(s.percentOf(s.members.single, DishGroup.soup), 150);
    });
  });
}
