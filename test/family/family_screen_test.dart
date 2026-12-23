import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_s9b.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/storage/safe_prefs.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/core/widgets/widgets.dart';
import 'package:my_app/features/family/data/family_providers.dart';
import 'package:my_app/features/family/domain/family.dart';
import 'package:my_app/features/family/presentation/family_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Loading extends FamilyNotifier {
  @override
  Future<List<FamilyMember>> build() => Future.any([]);
}

class _Broken extends FamilyNotifier {
  @override
  Future<List<FamilyMember>> build() async => throw StateError('broken');
}

class _NoWrite extends FamilyNotifier {
  @override
  Future<void> add(FamilyMember member) async => throw const StorageWriteException('family_v1');
}

Future<ProviderContainer> _open(
  WidgetTester tester, {
  FamilyNotifier Function()? notifier,
  Size size = const Size(420, 900),
  double scale = 1,
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [if (notifier != null) familyProvider.overrideWith(notifier)],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(theme: AppTheme.light(), home: const FamilyScreen()),
  ));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return container;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('empty family: a phrase and one add button', (tester) async {
    await _open(tester);
    expect(find.text(S.familyEmpty), findsOneWidget);
    expect(find.text(S.familyAdd), findsOneWidget);
    expect(find.textContaining('Разом '), findsNothing);
  });

  testWidgets('loading shows a skeleton and cannot add', (tester) async {
    await _open(tester, notifier: _Loading.new, settle: false);
    expect(find.byType(SkeletonList), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
  });

  testWidgets('a read error offers to try again', (tester) async {
    await _open(tester, notifier: _Broken.new);
    expect(find.text(SCommon.retry), findsOneWidget);
  });

  testWidgets('add a member, then delete it after a confirmation', (tester) async {
    final c = await _open(tester);
    await tester.tap(find.text(S.familyAdd));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Марко');
    await tester.tap(find.text(S.save));
    await tester.pumpAndSettle();
    expect(c.read(familyProvider).value!.single.name, 'Марко');
    expect(find.text('Марко'), findsOneWidget);
    expect(
        find.text(SS9b.familyLine(
            S.portionsFraction(c.read(familySummaryProvider).portionUnits), 2000)),
        findsOneWidget);

    await tester.tap(find.text('Марко'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(S.familyDelete));
    await tester.tap(find.text(S.familyDelete));
    await tester.pumpAndSettle();
    expect(find.text(SS9b.deleteMemberTitle), findsOneWidget);
    await tester.tap(find.text(S.cancel));
    await tester.pumpAndSettle();
    expect(c.read(familyProvider).value, hasLength(1));

    await tester.tap(find.text(S.familyDelete));
    await tester.pumpAndSettle();
    await tester.tap(
        find.descendant(of: find.byType(AlertDialog), matching: find.text(S.familyDelete)));
    await tester.pumpAndSettle();
    expect(c.read(familyProvider).value, isEmpty);
    expect(find.text(S.familyEmpty), findsOneWidget);
  });

  testWidgets('calories move by 100 from an odd value without rounding', (tester) async {
    SharedPreferences.setMockInitialValues({
      'family_v1': encodeFamily(const [
        FamilyMember(id: 'a', type: MemberType.adult, percent: 100, kcalGoal: 2050),
      ]),
    });
    final c = await _open(tester);
    await tester.tap(find.text(S.typeAdult));
    await tester.pumpAndSettle();
    final plus = find.byTooltip(SCommon.increase).last;
    await tester.ensureVisible(plus);
    await tester.tap(plus);
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.save));
    await tester.pumpAndSettle();
    expect(c.read(familyProvider).value!.single.kcalGoal, 2150);
  });

  testWidgets('a failed save keeps the sheet and what was typed', (tester) async {
    await _open(tester, notifier: _NoWrite.new);
    await tester.tap(find.text(S.familyAdd));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Марко');
    await tester.tap(find.text(S.save));
    await tester.pumpAndSettle();
    expect(find.text(SS9b.saveFailed), findsWidgets);
    expect(find.text('Марко'), findsOneWidget);
  });

  testWidgets('narrow phone with huge text: list and sheet do not overflow', (tester) async {
    SharedPreferences.setMockInitialValues({
      'family_v1': encodeFamily([
        FamilyMember.of('a', MemberType.senior, name: 'Олександра-Марія').copyWith(isSelf: true),
        FamilyMember.of('b', MemberType.toddler),
      ]),
    });
    await _open(tester, size: const Size(320, 640), scale: 2);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Олександра-Марія'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text(S.familyEdit), findsOneWidget);
  });
}
