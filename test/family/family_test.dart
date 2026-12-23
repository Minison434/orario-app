import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_common.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/family/data/family_providers.dart';
import 'package:my_app/features/family/domain/family.dart';
import 'package:my_app/features/family/presentation/family_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

FamilyMember member(MemberType type, {String id = 'a', String name = ''}) =>
    FamilyMember.of(id, type, name: name);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('kinds', () {
    test('each kind has a usual share and calories', () {
      expect(MemberType.adult.defaultPercent, 100);
      expect(MemberType.child.defaultPercent, 60);
      expect(MemberType.toddler.defaultPercent, 40);
      expect(MemberType.child.defaultKcal, lessThan(MemberType.adult.defaultKcal));
      for (final t in MemberType.values) {
        expect(t.defaultPercent, inInclusiveRange(minMemberPercent, maxMemberPercent));
        expect(t.defaultKcal, inInclusiveRange(minMemberKcal, maxMemberKcal));
      }
    });
  });

  group('what the family adds up to', () {
    test('no family: one portion, nothing to add up', () {
      const empty = FamilySummary([]);
      expect(empty.isEmpty, isTrue);
      expect(empty.defaultPortions, 1);
      expect(empty.totalKcalGoal, 0);
    });

    test('portions are the shares rounded up, never less than one', () {
      expect(FamilySummary([member(MemberType.adult)]).defaultPortions, 1);
      expect(FamilySummary([member(MemberType.toddler)]).defaultPortions, 1);
      // 1.6 -> 2
      expect(FamilySummary([member(MemberType.adult), member(MemberType.child)]).defaultPortions, 2);
      // 2.6 -> 3
      final three = FamilySummary([
        member(MemberType.adult, id: '1'),
        member(MemberType.adult, id: '2'),
        member(MemberType.child, id: '3'),
      ]);
      expect(three.portionUnits, closeTo(2.6, 0.001));
      expect(three.defaultPortions, 3);
      // exactly 2.0 stays 2, not 3
      expect(FamilySummary([member(MemberType.adult, id: '1'), member(MemberType.adult, id: '2')]).defaultPortions, 2);
    });

    test('the daily goals add up', () {
      final s = FamilySummary([member(MemberType.adult, id: '1'), member(MemberType.child, id: '2')]);
      expect(s.totalKcalGoal, 3500);
    });

    test('a dish is shared by the shares, the parts add up to the whole', () {
      final adult = member(MemberType.adult, id: '1');
      final child = member(MemberType.child, id: '2');
      final s = FamilySummary([adult, child]);
      // 1600 kcal on the table: 100/160 for the adult, 60/160 for the child.
      expect(s.kcalOf(adult, 1600), 1000);
      expect(s.kcalOf(child, 1600), 600);
      expect(s.kcalOf(adult, 1600) + s.kcalOf(child, 1600), 1600);
    });
  });

  group('saving', () {
    test('the family survives saving and loading', () {
      final list = [
        member(MemberType.adult, id: '1', name: 'Мама'),
        member(MemberType.child, id: '2').copyWith(percent: 55, kcalGoal: 1400),
      ];
      final back = decodeFamily(encodeFamily(list));
      expect(back.length, 2);
      expect(back[0].name, 'Мама');
      expect(back[1].type, MemberType.child);
      expect(back[1].percent, 55);
      expect(back[1].kcalGoal, 1400);
    });

    test('broken entries are skipped and values kept in range', () {
      const json = '[{"id":"1","type":"adult","percent":100,"kcal":2000},'
          '{"id":"2","type":"alien","percent":100,"kcal":2000},'
          '{"id":"3","type":"child","percent":900,"kcal":10},'
          '{"nonsense":true}]';
      final list = decodeFamily(json);
      expect(list.map((m) => m.id), ['1', '3']);
      expect(list[1].percent, maxMemberPercent);
      expect(list[1].kcalGoal, minMemberKcal);
      expect(decodeFamily('not json'), isEmpty);
      expect(decodeFamily(null), isEmpty);
    });

    test('a long name is cut', () {
      final json = encodeFamily([member(MemberType.adult, name: 'x' * 50)]);
      expect(decodeFamily(json).single.name.length, FamilyMember.maxNameLength);
    });

    test('nothing but kind, optional name, share and calories is written', () {
      final json = encodeFamily([member(MemberType.adult, id: '1', name: 'Мама')]);
      expect(json, '[{"id":"1","type":"adult","name":"Мама","percent":100,"kcal":2000}]');
    });
  });

  group('providers', () {
    test('adding, changing and removing are saved on the device', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      await c.read(familyProvider.future);
      final n = c.read(familyProvider.notifier);
      await n.add(member(MemberType.adult, id: '1'));
      await n.add(member(MemberType.child, id: '2'));
      expect(c.read(defaultPortionsProvider), 2);
      expect(c.read(effectiveCalorieGoalProvider), 3500);

      await n.change(member(MemberType.child, id: '2').copyWith(percent: 80));
      expect(c.read(familySummaryProvider).portionUnits, closeTo(1.8, 0.001));

      final prefs = await SharedPreferences.getInstance();
      expect(decodeFamily(prefs.getString('family_v1')).length, 2);

      await n.remove('1');
      await n.remove('2');
      expect(c.read(defaultPortionsProvider), 1);
      expect(prefs.getString('family_v1'), isNull);
    });

    test('without a family the single calorie goal is used', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      await c.read(familyProvider.future);
      expect(c.read(effectiveCalorieGoalProvider), 2000);
    });
  });

  group('words', () {

    test('portions with a fraction', () {
      expect(S.portionsFraction(2), '2 порції');
      expect(S.portionsFraction(2.6), '2,6 порції');
    });
  });

  group('the family screen', () {
    Future<void> open(WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: FamilyScreen())));
      await tester.pumpAndSettle();
    }

    testWidgets('add a child, edit the share, delete', (tester) async {
      await open(tester);
      expect(find.text(S.familyEmpty), findsOneWidget);

      await tester.tap(find.text(S.familyAdd));
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.typeChild));
      await tester.pumpAndSettle();
      // The kind sets the usual values.
      expect(find.text('60%'), findsOneWidget);
      expect(find.text('1\u00a0500'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Сашко');
      await tester.tap(find.byTooltip(SCommon.increase).first); // share 65%
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.save));
      await tester.pumpAndSettle();

      expect(find.text('Сашко'), findsOneWidget);
      // The share is not in the list, only in the sheet.
      expect(find.textContaining('65%'), findsNothing);
      expect(find.text(S.familyEmpty), findsNothing);
      expect(find.textContaining('Разом '), findsOneWidget);

      await tester.tap(find.text('Сашко'));
      await tester.pumpAndSettle();
      expect(find.text('65%'), findsOneWidget);
      await tester.ensureVisible(find.text(S.familyDelete));
      await tester.tap(find.text(S.familyDelete));
      await tester.pumpAndSettle();
      await tester.tap(
          find.descendant(of: find.byType(AlertDialog), matching: find.text(S.familyDelete)));
      await tester.pumpAndSettle();
      expect(find.text('Сашко'), findsNothing);
      expect(find.text(S.familyEmpty), findsOneWidget);
    });
  });
}
