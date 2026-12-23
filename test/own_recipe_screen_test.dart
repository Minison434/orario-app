import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_own.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/recipes/presentation/catalog/recipe_list_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // Single widget test per file on purpose: asset loading in the fake async
  // zone works only in the first test of a file.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('write a recipe, see it among one\'s own, open it, delete it', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        todayProvider.overrideWithValue(DateTime.utc(2026, 10, 14)),
      ],
      child: const OrarioApp(),
    ));
    await _settle(tester);

    await tester.tap(find.text(S.recipes).last);
    await _settle(tester);
    await tester.tap(find.byTooltip(S.ownAdd));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('choose_manual')));
    await _settle(tester);
    expect(find.text(S.ownNewTitle), findsOneWidget);

    // Saving an empty form says what is missing and does not save.
    await tester.tap(find.text(S.ownSave));
    await _settle(tester);
    // Under the field and in a message.
    expect(find.descendant(of: find.byType(TextField), matching: find.text(SOwn.titleShort)), findsOneWidget);
    expect(find.descendant(of: find.byType(SnackBar), matching: find.text(SOwn.titleShort)), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Моя картопля');
    // A product from the catalog.
    await tester.tap(find.text(S.ownAddIngredient));
    await _settle(tester);
    await tester.enterText(find.byType(TextField).last, 'Картопля');
    await _settle(tester);
    await tester.tap(find.text('Картопля').last);
    await _settle(tester);
    // A product that is not in the catalog.
    await tester.tap(find.text(S.ownAddIngredient));
    await _settle(tester);
    await tester.enterText(find.byType(TextField).last, 'Щавель');
    await _settle(tester);
    await tester.tap(find.text(S.ownCustom('Щавель')));
    await _settle(tester);
    expect(find.text(S.ownCustomNote), findsOneWidget);

    // Amounts: the 2nd and 3rd fields (the 1st is the name), then the step.
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(1), '500');
    await tester.enterText(fields.at(2), '1,5');
    await tester.enterText(find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == S.ownStepHint(1)), 'Зваріть і подавайте.');
    await tester.tap(find.text(S.ownSave));
    await _settle(tester);

    // Back in the list (new recipes are at its end, so search for it): there, and among one's own.
    expect(find.text(S.ownNewTitle), findsNothing);
    await tester.enterText(find.byType(SearchBar), 'Моя картопля');
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('quick_more')));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('quick_own')));
    await _settle(tester);
    // Close the sheet.
    await tester.tapAt(const Offset(10, 10));
    await _settle(tester);
    final tile = find.descendant(of: find.byType(RecipeListCard), matching: find.text('Моя картопля'));
    expect(tile, findsOneWidget);

    // Open it: steps are there, the menu has edit and delete.
    await tester.tap(tile);
    await _settle(tester);
    expect(find.text('Зваріть і подавайте.'), findsOneWidget);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await _settle(tester);
    expect(find.text(S.ownEdit), findsOneWidget);
    await tester.tap(find.text(S.ownDelete));
    await _settle(tester);
    // Confirm.
    await tester.tap(find.text(S.ownDelete).last);
    await _settle(tester);
    expect(find.descendant(of: find.byType(RecipeListCard), matching: find.text('Моя картопля')), findsNothing);
  });
}
