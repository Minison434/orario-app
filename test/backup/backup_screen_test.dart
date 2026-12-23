import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_b3.dart';
import 'package:my_app/core/l10n/s_s9a.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/core/storage/safe_prefs.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/features/backup/data/backup_service.dart';
import 'package:my_app/features/backup/domain/backup.dart';
import 'package:my_app/features/backup/presentation/backup_file_gateway.dart';
import 'package:my_app/features/backup/presentation/backup_screen.dart';
import 'package:my_app/features/family/data/family_providers.dart';
import 'package:my_app/features/family/domain/family.dart';
import 'package:my_app/features/own_recipes/domain/own_recipe.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/ratings/data/ratings_repository.dart';
import 'package:my_app/features/saved/data/saved_recipes.dart';
import 'package:my_app/features/settings/presentation/theme_mode_provider.dart';
import 'package:my_app/features/shopping/data/extra_items_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeGateway implements BackupFileGateway {
  _FakeGateway([this.text]) : usesFiles = false;

  _FakeGateway.files({this.text, this.saved = true, this.failure}) : usesFiles = true;

  @override
  final bool usesFiles;

  String? text;
  bool? saved = true;
  BackupFileError? failure;
  String? exported;
  String? fileName;

  @override
  Future<bool?> export(String json, {required String fileName}) async {
    exported = json;
    this.fileName = fileName;
    return saved;
  }

  @override
  Future<String?> import() async {
    final error = failure;
    if (error != null) throw BackupFileException(error);
    return text;
  }
}

class _FailingService extends BackupService {
  const _FailingService();

  @override
  Future<void> restore(String source) async => throw const StorageWriteException('x');
}

class _SlowService extends BackupService {
  _SlowService(this.gate);

  final Completer<void> gate;
  int calls = 0;

  @override
  Future<void> restore(String source) {
    calls++;
    return gate.future;
  }
}

String _file(Map<String, Object> data) => jsonEncode({
      'format': backupFormat,
      'version': backupVersion,
      'createdAt': '2026-12-01T10:00:00Z',
      'data': data,
    });

PlanEntry _entry(String id, String recipe) => PlanEntry(
      date: DateTime.utc(2026, 12, 1),
      meal: MealType.lunch,
      recipeId: recipe,
      portions: 1,
      id: id,
    );

OwnRecipe _ownRecipe(String id) => OwnRecipe(
      id: 'own_$id',
      title: 'Страва $id',
      servings: 1,
      minutes: 5,
      lines: [OwnLine(ingredientId: 'own_p_$id', amount: 100, unit: Unit.g)],
      steps: const ['Змішайте.'],
      customs: {'own_p_$id': 'Продукт $id'},
    );

Map<String, Object> _data(String tag, {int stars = 3}) => {
      'meal_plan_v1': encodePlan([_entry('e-$tag', 'r_$tag')]),
      'saved_recipes_v1': jsonEncode(['s_$tag']),
      'family_v1': encodeFamily([FamilyMember.of('m_$tag', MemberType.adult, name: tag)]),
      'rating_r_$tag': stars,
    };

Future<Map<String, Object?>> _snapshot() async {
  final prefs = await SharedPreferences.getInstance();
  return {for (final k in prefs.getKeys()) k: prefs.get(k)};
}

Future<ProviderContainer> _pump(
  WidgetTester tester,
  _FakeGateway gateway, {
  List<Override> overrides = const [],
}) async {
  final container = ProviderContainer(overrides: [
    backupFileGatewayProvider.overrideWithValue(gateway),
    ...overrides,
  ]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(theme: AppTheme.light(), home: const BackupScreen()),
  ));
  await tester.pumpAndSettle();
  return container;
}

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('export hands a valid backup to the gateway', (tester) async {
    SharedPreferences.setMockInitialValues(_data('old'));
    final gateway = _FakeGateway();
    await _pump(tester, gateway);
    expect(find.text(SS9a.photosNotInCopy), findsOneWidget);
    expect(find.text(SS9a.notEncrypted), findsOneWidget);
    expect(find.text(SS9a.saveFile), findsNothing);

    await _tap(tester, SS9a.copy);
    expect(parseBackup(gateway.exported!)['saved_recipes_v1'], '["s_old"]');
    expect(gateway.fileName, endsWith('.json'));
    expect(find.text(SS9a.copied), findsOneWidget);
  });

  for (final (name, text, message) in [
    ('an empty clipboard', '', SS9a.clipboardEmpty),
    ('a foreign text', 'привіт', SS9a.notOurCopy),
    ('a damaged copy', _file({'kcal_goal_v1': 'many'}), SB3.error(BackupError.damaged)),
  ]) {
    testWidgets('$name is refused and nothing is written', (tester) async {
      SharedPreferences.setMockInitialValues(_data('old'));
      final before = await _snapshot();
      await _pump(tester, _FakeGateway(text));
      await _tap(tester, SS9a.restoreFromCopied);
      expect(find.text(message), findsOneWidget);
      expect(find.text(SS9a.restore), findsNothing);
      expect(await _snapshot(), before);
    });
  }

  testWidgets('the preview shows the counts and cancel changes nothing', (tester) async {
    SharedPreferences.setMockInitialValues(_data('old'));
    final before = await _snapshot();
    await _pump(
      tester,
      _FakeGateway(_file({..._data('new'), 'own_recipes_v1': '[{},{}]'})),
    );
    await _tap(tester, SS9a.restoreFromCopied);
    expect(find.text(SS9a.ownRecipes(2)), findsOneWidget);
    expect(find.text(SS9a.planDays(1)), findsOneWidget);
    expect(find.text(SS9a.replaceNote), findsOneWidget);
    await _tap(tester, SS9a.cancel);
    expect(find.text(SS9a.replaceNote), findsNothing);
    expect(await _snapshot(), before);
  });

  testWidgets('the confirm sheet warns about unreadable records only for a damaged file', (tester) async {
    final intact = _file({'own_recipes_v1': encodeOwnRecipes([_ownRecipe('a'), _ownRecipe('b')])});
    await _pump(tester, _FakeGateway(intact));
    await _tap(tester, SS9a.restoreFromCopied);
    expect(find.text(SS9a.replaceNote), findsOneWidget);
    expect(find.text(SS9a.unreadableNote), findsNothing);
    await _tap(tester, SS9a.cancel);

    final damaged = _file({'own_recipes_v1': jsonEncode([jsonDecode(encodeOwnRecipes([_ownRecipe('a')])).single, {}])});
    await _pump(tester, _FakeGateway(damaged));
    await _tap(tester, SS9a.restoreFromCopied);
    expect(find.text(SS9a.replaceNote), findsOneWidget);
    expect(find.text(SS9a.unreadableNote), findsOneWidget);
  });

  testWidgets('a change after a restore keeps the restored data', (tester) async {
    SharedPreferences.setMockInitialValues(_data('old'));
    final container = await _pump(tester, _FakeGateway(_file(_data('new', stars: 5))));
    // Other screens hold the old data.
    for (final p in [mealPlanProvider, savedRecipesProvider, familyProvider, ratingsProvider, extraItemsProvider]) {
      container.listen(p, (_, _) {});
    }
    await tester.pumpAndSettle();
    expect(container.read(savedRecipesProvider).value, ['s_old']);

    await _tap(tester, SS9a.restoreFromCopied);
    await _tap(tester, SS9a.restore);
    expect(find.text(SS9a.restored), findsOneWidget);

    await container
        .read(mealPlanProvider.notifier)
        .add(date: DateTime.utc(2026, 12, 2), meal: MealType.dinner, recipeId: 'r_next');
    await container.read(savedRecipesProvider.notifier).toggle('s_next');
    await container.read(familyProvider.notifier).add(FamilyMember.of('m_next', MemberType.child));
    await container.read(ratingsProvider.notifier).rate('r_next', 2);
    await container.read(extraItemsProvider.notifier).add('Сіль');

    final prefs = await SharedPreferences.getInstance();
    expect(decodePlan(prefs.getString('meal_plan_v1')).map((e) => e.recipeId), ['r_new', 'r_next']);
    expect(jsonDecode(prefs.getString('saved_recipes_v1')!), ['s_next', 's_new']);
    expect(decodeFamily(prefs.getString('family_v1')).map((m) => m.id), ['m_new', 'm_next']);
    expect(prefs.getInt('rating_r_new'), 5);
    expect(container.read(ratingsProvider).value, containsPair('r_new', 5));
  });

  testWidgets('the restored theme wins over the one picked in this session', (tester) async {
    final container = await _pump(tester, _FakeGateway(_file({'theme_mode_v1': 'light'})));
    container.listen(themeModeProvider, (_, _) {});
    container.read(themeModeProvider.notifier).set(ThemeMode.dark);
    await tester.pumpAndSettle();

    await _tap(tester, SS9a.restoreFromCopied);
    await _tap(tester, SS9a.restore);
    expect(container.read(themeModeProvider), ThemeMode.light);
  });

  testWidgets('a failed write shows a message and keeps the data', (tester) async {
    SharedPreferences.setMockInitialValues(_data('old'));
    final before = await _snapshot();
    await _pump(
      tester,
      _FakeGateway(_file(_data('new'))),
      overrides: [backupServiceProvider.overrideWithValue(const _FailingService())],
    );
    await _tap(tester, SS9a.restoreFromCopied);
    await _tap(tester, SS9a.restore);
    expect(find.text(SS9a.restoreFailed), findsOneWidget);
    expect(await _snapshot(), before);
  });

  testWidgets('while restoring the screen is locked', (tester) async {
    final service = _SlowService(Completer<void>());
    await _pump(
      tester,
      _FakeGateway(_file(_data('new'))),
      overrides: [backupServiceProvider.overrideWithValue(service)],
    );
    await _tap(tester, SS9a.restoreFromCopied);
    await tester.tap(find.text(SS9a.restore));
    // The progress bar never settles: pump fixed steps.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(tester.widget<PopScope>(find.byType(PopScope).first).canPop, isFalse);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, SS9a.copy)).onPressed, isNull);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await tester.tap(find.text(SS9a.restoreFromCopied), warnIfMissed: false);
    await tester.pump();
    expect(service.calls, 1);

    service.gate.complete();
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, SS9a.copy)).onPressed, isNotNull);
  });

  group('files', () {
    for (final (name, saved, message) in [
      ('saved', true, SS9a.fileSaved),
      ('not saved', false, SS9a.fileSaveFailed),
      ('cancelled', null, null),
    ]) {
      testWidgets('a file that is $name', (tester) async {
        SharedPreferences.setMockInitialValues(_data('old'));
        final gateway = _FakeGateway.files(saved: saved);
        await _pump(tester, gateway);
        expect(find.text(SB3.photosNotIncluded), findsOneWidget);
        expect(find.text(SB3.notEncrypted), findsOneWidget);
        expect(find.text(SS9a.copyHint), findsNothing);
        expect(find.text(SS9a.copy), findsNothing);

        await _tap(tester, SS9a.saveFile);
        expect(gateway.fileName, matches(RegExp(r'^orario-\d{4}-\d{2}-\d{2}\.json$')));
        expect(parseBackup(gateway.exported!)['saved_recipes_v1'], '["s_old"]');
        if (message == null) {
          expect(find.byType(SnackBar), findsNothing);
        } else {
          expect(find.text(message), findsOneWidget);
        }
        expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
      });
    }

    testWidgets('a cancelled open says nothing', (tester) async {
      await _pump(tester, _FakeGateway.files());
      await _tap(tester, SS9a.restoreFromFile);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.byIcon(Icons.error_outline_rounded), findsNothing);
      expect(find.text(SS9a.restore), findsNothing);
    });

    for (final (name, gateway, message) in [
      ('too large', _FakeGateway.files(failure: BackupFileError.tooLarge), SB3.error(BackupError.tooLarge)),
      ('unreadable', _FakeGateway.files(failure: BackupFileError.readFailed), SS9a.fileReadFailed),
      ('empty', _FakeGateway.files(text: ''), SS9a.notOurCopy),
    ]) {
      testWidgets('a file that is $name is refused and nothing is written', (tester) async {
        SharedPreferences.setMockInitialValues(_data('old'));
        final before = await _snapshot();
        await _pump(tester, gateway);
        await _tap(tester, SS9a.restoreFromFile);
        expect(find.text(message), findsOneWidget);
        expect(find.text(SS9a.restore), findsNothing);
        expect(await _snapshot(), before);
      });
    }

    testWidgets('a file is restored after the confirmation', (tester) async {
      SharedPreferences.setMockInitialValues(_data('old'));
      await _pump(tester, _FakeGateway.files(text: _file(_data('new'))));
      await _tap(tester, SS9a.restoreFromFile);
      expect(find.text(SS9a.replaceNote), findsOneWidget);
      await _tap(tester, SS9a.restore);
      expect(find.text(SS9a.restored), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(jsonDecode(prefs.getString('saved_recipes_v1')!), contains('s_new'));
    });
  });
}
