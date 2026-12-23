import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/own_recipes/domain/own_recipe.dart';
import 'package:my_app/features/own_recipes/domain/recipe_page.dart';

final _source = Uri.parse('https://example.com/borscht');

RecipePage? _parse(String html, [Map<String, String> catalog = const {}]) =>
    parseRecipePage(html, _source, catalog);

String _block(Object json) => '<script type="application/ld+json">${jsonEncode(json)}</script>';

RecipePage? _recipe(Map<String, Object?> extra, [Map<String, String> catalog = const {}]) => _parse(
      _block({'@type': 'Recipe', 'name': 'Тест', 'recipeIngredient': ['2 яйця'], ...extra}),
      catalog,
    );

const _catalog = {'flour': 'Борошно пшеничне', 'milk': 'Молоко'};

const _pancakesHtml = '''
<!DOCTYPE html>
<html lang="uk">
<head>
<title>Млинці</title>
<script type="application/ld+json">
{
  "@context": "https://schema.org",
  "@type": "Recipe",
  "name": "Млинці &amp; кефір",
  "recipeYield": "4 порції",
  "totalTime": "PT1H30M",
  "recipeIngredient": ["200 г борошна", "2 яйця", "1/2 л молока", "Сіль за смаком"],
  "recipeInstructions": [
    {"@type": "HowToStep", "text": "Змішайте інгредієнти."},
    {"@type": "HowToStep", "text": "1. Смажте на сковороді."}
  ]
}
</script>
</head>
<body><p>Смачні млинці.</p></body>
</html>
''';

void main() {
  group('simple recipe', () {
    test('reads title, lines with catalog ids, skipped line, steps, servings and time', () {
      final page = _parse(_pancakesHtml, _catalog);
      expect(page, isNotNull);
      expect(page!.source, _source);
      expect(page.recipe.title, 'Млинці & кефір');

      expect(page.recipe.lines.length, 3);
      expect(page.recipe.lines[0].name, 'борошна');
      expect(page.recipe.lines[0].amount, 200);
      expect(page.recipe.lines[0].unit, Unit.g);
      expect(page.recipe.lines[0].ingredientId, 'flour');

      expect(page.recipe.lines[1].name, 'яйця');
      expect(page.recipe.lines[1].unit, Unit.pcs);
      expect(page.recipe.lines[1].ingredientId, isNull);

      expect(page.recipe.lines[2].amount, 500);
      expect(page.recipe.lines[2].unit, Unit.ml);
      expect(page.recipe.lines[2].ingredientId, 'milk');

      expect(page.recipe.skipped, ['Сіль за смаком']);
      expect(page.recipe.steps, ['Змішайте інгредієнти.', 'Смажте на сковороді.']);
      expect(page.servings, 4);
      expect(page.minutes, 90);
    });
  });

  group('English recipe', () {
    test('converts g, tbsp and tsp; skips cups', () {
      final page = _recipe(
        {
          'name': 'Pancakes',
          'recipeIngredient': [
            '200 g flour',
            '2 tbsp of oil',
            '1 cup milk',
            '1 1/2 cups sugar',
            '3 eggs',
            '1 tsp salt',
          ],
          'prepTime': 'PT10M',
          'cookTime': 'PT15M',
          'recipeYield': ['2', '4 servings'],
          'recipeInstructions': 'Mix.',
        },
      );
      expect(page, isNotNull);
      final lines = page!.recipe.lines;
      expect(lines.length, 4);
      expect(lines[0].name, 'flour');
      expect(lines[0].amount, 200);
      expect(lines[0].unit, Unit.g);
      expect(lines[1].name, 'oil');
      expect(lines[1].amount, 2);
      expect(lines[1].unit, Unit.tbsp);
      expect(lines[2].name, 'eggs');
      expect(lines[2].unit, Unit.pcs);
      expect(lines[3].name, 'salt');
      expect(lines[3].unit, Unit.tsp);
      expect(page.recipe.skipped, ['1 cup milk', '1 1/2 cups sugar']);
      expect(page.recipe.steps, ['Mix.']);
      expect(page.servings, 2);
      expect(page.minutes, 25);
    });
  });

  group('finding the recipe', () {
    test('skips a first block of another type and a recipe without content', () {
      final html = '''
<script type="application/ld+json">{"@context":"https://schema.org","@type":"WebSite","name":"Кухня"}</script>
<script type="application/ld+json">{"@type":"Recipe","name":"Порожній"}</script>
<script type="application/ld+json">{"@type":"Recipe","name":"Оладки","recipeIngredient":["1 яйце"],"recipeInstructions":"Змішати."}</script>
''';
      final page = _parse(html);
      expect(page, isNotNull);
      expect(page!.recipe.title, 'Оладки');
    });

    test('reads a Recipe inside @graph', () {
      final page = _parse(_block({
        '@context': 'https://schema.org',
        '@graph': [
          {'@type': 'WebPage', 'name': 'Сторінка'},
          {'@type': 'Recipe', 'name': 'Борщ', 'recipeIngredient': ['1 буряк'], 'recipeInstructions': 'Варити.'},
        ],
      }));
      expect(page, isNotNull);
      expect(page!.recipe.title, 'Борщ');
      expect(page.recipe.lines.single.name, 'буряк');
    });

    test('accepts @type as a list and schema.org URL forms', () {
      final list = _parse(_block({
        '@type': ['Thing', 'Recipe'],
        'name': 'Суп',
        'recipeIngredient': ['1 цибулина'],
      }));
      expect(list!.recipe.title, 'Суп');

      final url = _parse(_block({
        '@type': 'https://schema.org/Recipe',
        'name': 'Каша',
        'recipeIngredient': ['100 г крупи'],
      }));
      expect(url!.recipe.title, 'Каша');
    });

    test('a broken block is skipped and the next one works; raw line break inside a string is repaired', () {
      final html = '<script type="application/ld+json">{"@type": "Recipe", "name": }</script>\n'
          "<SCRIPT TYPE=application/ld+json>//<![CDATA[\n"
          '{"@type":"Recipe","name":"Борщ\n з буряком","recipeIngredient":["1 буряк"]}\n'
          '//]]></SCRIPT>';
      final page = _parse(html);
      expect(page, isNotNull);
      expect(page!.recipe.title, 'Борщ з буряком');
      expect(page.recipe.lines.length, 1);
    });

    test('CDATA wrapper without slashes is stripped', () {
      final html = '<script type="application/ld+json"><![CDATA[{"@type":"Recipe","name":"Млинець",'
          '"recipeIngredient":["1 яйце"]}]]></script>';
      expect(_parse(html)!.recipe.title, 'Млинець');
    });

    test('no markup gives null', () {
      expect(_parse('<html><body>Рецепт: 200 г борошна</body></html>'), isNull);
    });

    test('only broken JSON gives null', () {
      final html = '<script type="application/ld+json">{"@type":"Recipe","name":"Борщ"</script>';
      expect(_parse(html), isNull);
    });

    test('Recipe without ingredients and steps gives null', () {
      expect(_parse(_block({'@type': 'Recipe', 'name': 'Порожній рецепт'})), isNull);
      expect(
        _parse(_block({'@type': 'Recipe', 'name': 'Порожній', 'recipeIngredient': [], 'recipeInstructions': []})),
        isNull,
      );
    });
  });

  group('text cleaning', () {
    test('tags and nbsp are removed from the title', () {
      expect(_recipe({'name': '<b>Борщ</b>&nbsp;з&nbsp;буряком'})!.recipe.title, 'Борщ з буряком');
    });

    test('numeric entity is decoded', () {
      expect(_recipe({'name': '&#1041;орщ'})!.recipe.title, 'Борщ');
    });

    test('double escaped entity is decoded once more', () {
      expect(_recipe({'name': 'Борщ &amp;lt;3'})!.recipe.title, 'Борщ <3');
    });

    test('unknown entity stays as it is', () {
      expect(_recipe({'name': 'A &foo; B'})!.recipe.title, 'A &foo; B');
    });

    test('br and paragraph ends become spaces inside one step', () {
      final page = _recipe({
        'recipeInstructions': ['Варіть 5&nbsp;хв.<br>Охолодіть &ndash; &laquo;готово&raquo;'],
      });
      expect(page!.recipe.steps, ['Варіть 5 хв. Охолодіть – «готово»']);
    });

    test('"<5 хв" survives tag removal', () {
      final page = _recipe({'recipeInstructions': 'Тримайте <5 хв на вогні'});
      expect(page!.recipe.steps, ['Тримайте <5 хв на вогні']);
    });

    test('"1½ склянки молока" is 375 ml of milk', () {
      final page = _recipe({'recipeIngredient': ['1½ склянки молока']}, _catalog);
      final line = page!.recipe.lines.single;
      expect(line.name, 'молока');
      expect(line.amount, 375);
      expect(line.unit, Unit.ml);
      expect(line.ingredientId, 'milk');
    });
  });

  group('instructions', () {
    test('string is split into lines', () {
      final page = _recipe({'recipeInstructions': 'Крок один.\nКрок два.'});
      expect(page!.recipe.steps, ['Крок один.', 'Крок два.']);
    });

    test('list of strings, markers removed, "1.5" kept in text', () {
      final page = _recipe({'recipeInstructions': ['Перший крок', '2. Другий крок', 'Додайте 1.5 л води']});
      expect(page!.recipe.steps, ['Перший крок', 'Другий крок', 'Додайте 1.5 л води']);
    });

    test('HowToStep uses text, else name', () {
      final page = _recipe({
        'recipeInstructions': [
          {'@type': 'HowToStep', 'name': 'Назва кроку'},
          {'@type': 'HowToStep', 'text': 'Текст', 'name': 'Інше'},
        ],
      });
      expect(page!.recipe.steps, ['Назва кроку', 'Текст']);
    });

    test('single HowToStep map', () {
      final page = _recipe({'recipeInstructions': {'@type': 'HowToStep', 'text': 'Один крок'}});
      expect(page!.recipe.steps, ['Один крок']);
    });

    test('HowToSection name is not a step; ItemList and ListItem are walked', () {
      final page = _recipe({
        'recipeInstructions': [
          {
            '@type': 'HowToSection',
            'name': 'Тісто',
            'itemListElement': [
              {'@type': 'HowToStep', 'text': 'Змішати'},
            ],
          },
          {
            '@type': 'ItemList',
            'itemListElement': [
              {
                '@type': 'ListItem',
                'item': {'@type': 'HowToStep', 'text': 'Підігріти'},
              },
            ],
          },
        ],
      });
      expect(page!.recipe.steps, ['Змішати', 'Підігріти']);
    });
  });

  group('servings', () {
    test('number', () {
      expect(_recipe({'recipeYield': 6})!.servings, 6);
    });

    test('string takes the first integer', () {
      expect(_recipe({'recipeYield': '4-6'})!.servings, 4);
      expect(_recipe({'recipeYield': '4 порції'})!.servings, 4);
    });

    test('list takes the first valid value', () {
      expect(_recipe({'recipeYield': ['abc', 25, 3]})!.servings, 3);
    });

    test('out of range gives null', () {
      expect(_recipe({'recipeYield': 25})!.servings, isNull);
      expect(_recipe({'recipeYield': '30 порцій'})!.servings, isNull);
      expect(_recipe({'recipeYield': 0})!.servings, isNull);
    });

    test('wrong type gives null and does not throw', () {
      final page = _recipe({'recipeYield': {'a': 1}});
      expect(page, isNotNull);
      expect(page!.servings, isNull);
    });
  });

  group('minutes', () {
    test('ISO duration totalTime; seconds ignored', () {
      expect(_recipe({'totalTime': 'PT1H30M'})!.minutes, 90);
      expect(_recipe({'totalTime': 'PT2H'})!.minutes, 120);
      expect(_recipe({'totalTime': 'PT1H30M45S'})!.minutes, 90);
    });

    test('out of range gives null', () {
      expect(_recipe({'totalTime': 'P1DT2H'})!.minutes, isNull);
      expect(_recipe({'totalTime': 'PT11H40M'})!.minutes, isNull);
    });

    test('prepTime + cookTime when totalTime is missing', () {
      expect(_recipe({'prepTime': 'PT10M', 'cookTime': 'PT1H'})!.minutes, 70);
    });

    test('unparseable totalTime falls back to the parts that parse', () {
      expect(_recipe({'totalTime': 'soon', 'prepTime': 'PT5M'})!.minutes, 5);
    });

    test('wrong type is ignored', () {
      expect(_recipe({'totalTime': 90})!.minutes, isNull);
    });
  });

  group('wrong JSON types', () {
    test('never throws and keeps what is valid', () {
      final page = _parse(_block({
        '@type': 'Recipe',
        'name': 123,
        'recipeIngredient': ['2 яйця'],
        'recipeInstructions': 7,
        'recipeYield': {'a': 1},
        'totalTime': 90,
      }));
      expect(page, isNotNull);
      expect(page!.recipe.title, isNull);
      expect(page.recipe.lines.length, 1);
      expect(page.recipe.steps, isEmpty);
      expect(page.servings, isNull);
      expect(page.minutes, isNull);
    });
  });

  group('limits', () {
    test('50 ingredients give maxLines', () {
      final page = _recipe({'recipeIngredient': List.generate(50, (i) => '${i + 1} г крупа')});
      expect(page!.recipe.lines.length, maxLines);
    });

    test('35 steps give maxSteps', () {
      final page = _recipe({'recipeInstructions': List.generate(35, (i) => 'Крок ${i + 1}.')});
      expect(page!.recipe.steps.length, maxSteps);
    });

    test('long title is cut to maxTitleLength', () {
      final page = _recipe({'name': 'A' * 80});
      expect(page!.recipe.title!.length, maxTitleLength);
    });

    test('long step is cut to maxStepLength', () {
      final page = _recipe({'recipeInstructions': ['б' * 600]});
      expect(page!.recipe.steps.single.length, maxStepLength);
    });
  });

  group('water', () {
    test('water is not a line; its amount is the first step', () {
      final page = _recipe({
        'recipeIngredient': ['200 г борошна', 'Вода 2 л'],
        'recipeInstructions': ['Змішайте.'],
      });
      expect(page!.recipe.lines.length, 1);
      expect(page.recipe.lines.single.name, 'борошна');
      expect(page.recipe.steps, ['Вода: 2000 мл.', 'Змішайте.']);
    });

    test('water only is a recipe', () {
      final page = _recipe({'recipeIngredient': ['Холодна вода 500 мл']});
      expect(page!.recipe.lines, isEmpty);
      expect(page.recipe.steps, ['Вода: 500 мл.']);
    });

    test('coconut water is an ingredient', () {
      final page = _recipe({'recipeIngredient': ['Кокосова вода 200 мл']});
      expect(page!.recipe.lines.single.name, 'Кокосова вода');
    });

    test('a full steps list sends the water to skipped, the steps stay', () {
      final page = _recipe({
        'recipeIngredient': ['Вода 2 л'],
        'recipeInstructions': List.generate(35, (i) => 'Крок ${i + 1}.'),
      });
      expect(page!.recipe.steps.length, maxSteps);
      expect(page.recipe.skipped, ['Вода: 2000 мл.']);
    });

    test('drops, pinches and dashes go to skipped', () {
      final page = _recipe({
        'recipeIngredient': ['2 drops vanilla extract', '1 dash of bitters', '1 pinch of salt'],
      });
      expect(page!.recipe.lines, isEmpty);
      expect(page.recipe.skipped.length, 3);
    });
  });

  group('title', () {
    test('a long title is cut at the last space inside the limit', () {
      final words = List.generate(12, (i) => 'слово$i').join(' ');
      final page = _recipe({'name': words});
      final title = page!.recipe.title!;
      expect(title.length <= maxTitleLength, isTrue);
      expect(words.startsWith(title), isTrue);
      expect(words[title.length], ' ');
    });

    test('a separator at the cut is dropped', () {
      final name = '${'а' * 55} - ${'б' * 20}';
      final page = _recipe({'name': name});
      expect(page!.recipe.title, 'а' * 55);
    });

    test('a single long word is cut hard', () {
      final page = _recipe({'name': 'Ж' * 90});
      expect(page!.recipe.title, 'Ж' * maxTitleLength);
    });
  });
}
