import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_s3.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/money/money_format.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/recipes/presentation/catalog/recipe_list_card.dart';

const _recipe = Recipe(
  id: 'x',
  title: 'Борщ',
  servings: 4,
  minutes: 60,
  ingredients: [],
  steps: [],
);

Future<void> _pump(WidgetTester tester, Widget card, {double? textScale}) async {
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light(),
    builder: textScale == null
        ? null
        : (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
    home: Scaffold(body: ListView(children: [card])),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows title, time, price and trailing; reacts to a tap', (tester) async {
    var taps = 0;
    const price = Money.uah(42, 50);
    await _pump(
      tester,
      RecipeListCard(
        recipe: _recipe,
        servingPrice: price,
        onTap: () => taps++,
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );

    expect(find.text('Борщ'), findsOneWidget);
    expect(find.text('1 год · ${price.uahShort.replaceFirst(' грн', '\u00a0грн')}'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
    await tester.tap(find.text('Борщ'));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('a missing price is said in words', (tester) async {
    await _pump(
      tester,
      const RecipeListCard(recipe: _recipe, servingPrice: null, onTap: null),
    );

    expect(find.text('1 год · ціни немає'), findsOneWidget);
  });

  testWidgets('demo and approximate marks are in the line', (tester) async {
    const price = Money.uah(30);
    await _pump(
      tester,
      const RecipeListCard(
        recipe: _recipe,
        servingPrice: price,
        onTap: null,
        demo: true,
        approximate: true,
      ),
    );

    expect(find.text('1 год · від ${price.uahShort.replaceFirst(' грн', '\u00a0грн')}, ${SS3.demo}'), findsOneWidget);
  });

  testWidgets('fits a narrow screen with large text', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _pump(
      tester,
      const RecipeListCard(
        recipe: Recipe(
          id: 'x',
          title: 'Дуже довга назва страви з великою кількістю інгредієнтів і уточнень',
          servings: 4,
          minutes: 60,
          ingredients: [],
          steps: [],
          isOwn: true,
        ),
        servingPrice: Money.uah(1234, 56),
        onTap: null,
        approximate: true,
        demo: true,
        trailing: Icon(Icons.chevron_right_rounded),
      ),
      textScale: 2,
    );

    expect(tester.takeException(), isNull);
  });
}
