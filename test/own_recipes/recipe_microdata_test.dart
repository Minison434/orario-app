import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/own_recipes/domain/recipe_microdata.dart';
import 'package:my_app/features/own_recipes/domain/recipe_page.dart';

final _source = Uri.parse('https://example.com/pancakes');

const _page = '''
<html><body>
<div itemscope itemtype="https://schema.org/Recipe">
  <h1 itemprop="name">Оладки</h1>
  <div itemprop="author" itemscope itemtype="https://schema.org/Person"><span itemprop="name">Анна</span></div>
  <meta itemprop="recipeYield" content="4 порції">
  <time itemprop="prepTime" datetime="PT15M">15 хв</time>
  <time itemprop="cookTime" datetime="PT20M">20 хв</time>
  <ul>
    <li itemprop="recipeIngredient">Борошно,   200 г</li>
    <li itemprop="recipeIngredient">2 яйця</li>
  </ul>
  <ol>
    <li itemprop="recipeInstructions"><p>1) Змішайте.</p><p>2) Смажте.</p></li>
    <li itemprop="recipeInstructions">Подавайте
  гарячими</li>
  </ol>
</div>
</body></html>
''';

void main() {
  group('microdataRecipe', () {
    test('reads name, ingredients, instructions, yield and times', () {
      final m = microdataRecipe(_page);
      expect(m, isNotNull);
      expect(m!['name'], 'Оладки');
      expect(m['recipeIngredient'], ['Борошно, 200 г', '2 яйця']);
      expect(m['recipeInstructions'], '<p>1) Змішайте.</p><p>2) Смажте.</p><br>Подавайте гарячими');
      expect(m['recipeYield'], '4 порції');
      expect(m['prepTime'], 'PT15M');
      expect(m['cookTime'], 'PT20M');
      expect(m['totalTime'], isNull);
    });

    test('the author name inside a nested item is not the recipe name', () {
      final m = microdataRecipe(_page);
      expect(m!['name'], isNot('Анна'));
    });

    test('a nested HowToStep item gives its inner HTML as it is', () {
      final m = microdataRecipe('''
<div itemscope itemtype="https://schema.org/Recipe">
  <div itemprop="recipeInstructions" itemscope itemtype="https://schema.org/HowToStep"><span itemprop="text">Крок 1</span></div>
</div>''');
      expect(m!['recipeInstructions'], '<span itemprop="text">Крок 1</span>');
    });

    test('several separate instruction elements are joined with <br>', () {
      final m = microdataRecipe('''
<div itemscope itemtype="https://schema.org/Recipe">
  <li itemprop="recipeInstructions">Перший крок</li>
  <li itemprop="recipeInstructions">Другий крок</li>
  <li itemprop="recipeInstructions">Третій крок</li>
</div>''');
      expect(m!['recipeInstructions'], 'Перший крок<br>Другий крок<br>Третій крок');
    });

    test('no instruction elements give an empty string', () {
      final m = microdataRecipe('<div itemscope itemtype="https://schema.org/Recipe"><span itemprop="name">Борщ</span></div>');
      expect(m!['recipeInstructions'], '');
    });

    test('unclosed li elements close each other; the ingredients are still read', () {
      final m = microdataRecipe(
        '<div itemscope itemtype="https://schema.org/Recipe"><h1 itemprop="name">Суп'
        '<li itemprop="recipeIngredient">Вода<li itemprop="recipeIngredient">Картопля</div>',
      );
      expect(m, isNotNull);
      expect(m!['recipeIngredient'], ['Вода', 'Картопля']);
      expect((m['name'] as String).startsWith('Суп'), isTrue);
    });

    test('an end tag without a start tag is ignored', () {
      final m = microdataRecipe(
        '</span></div><div itemscope itemtype="http://schema.org/Recipe">'
        '<span itemprop="name">Борщ</span></span></div>',
      );
      expect(m!['name'], 'Борщ');
    });

    test('no Recipe item gives null, also for empty text', () {
      expect(microdataRecipe('<div itemprop="name">Борщ</div>'), isNull);
      expect(microdataRecipe('<div itemscope itemtype="https://schema.org/Person"><span itemprop="name">Х</span></div>'), isNull);
      expect(microdataRecipe(''), isNull);
    });

    test('comments and scripts are not read', () {
      final m = microdataRecipe('''
<!-- <div itemscope itemtype="https://schema.org/Recipe"> -->
<script>var s = '<span itemprop="name">Фейк</span>';</script>
<div itemscope itemtype="https://schema.org/Recipe"><span itemprop="name">Млинці</span></div>''');
      expect(m!['name'], 'Млинці');
    });
  });

  group('parseRecipePage falls back to microdata', () {
    test('a page with microdata only gives a recipe', () {
      final page = parseRecipePage(_page, _source, const {});
      expect(page, isNotNull);
      expect(page!.recipe.title, 'Оладки');
      expect(page.recipe.lines.map((l) => l.name), ['Борошно', 'яйця']);
      expect(page.servings, 4);
      expect(page.minutes, 35);
    });

    test('one element with several <p> steps gives one step per <p>', () {
      const html = '''
<div itemscope itemtype="https://schema.org/Recipe"><span itemprop="name">Борщ</span>
  <ol><li itemprop="recipeInstructions"><p>1) Звари буряк.</p><p>2) Додай капусту.</p><p>3) Подавай.</p></li></ol>
</div>''';
      final page = parseRecipePage(html, _source, const {});
      expect(page!.recipe.steps, ['Звари буряк.', 'Додай капусту.', 'Подавай.']);
    });

    test('several separate instruction elements give several steps', () {
      const html = '''
<div itemscope itemtype="https://schema.org/Recipe"><span itemprop="name">Борщ</span>
  <li itemprop="recipeInstructions">Звари буряк.</li>
  <li itemprop="recipeInstructions">Додай капусту.</li>
</div>''';
      final page = parseRecipePage(html, _source, const {});
      expect(page!.recipe.steps, ['Звари буряк.', 'Додай капусту.']);
    });

    test('JSON-LD has priority over microdata', () {
      const html = '''
<script type="application/ld+json">{"@type": "Recipe", "name": "З JSON-LD", "recipeIngredient": ["1 яйце"]}</script>
<div itemscope itemtype="https://schema.org/Recipe"><span itemprop="name">Мікро</span></div>''';
      final page = parseRecipePage(html, _source, const {});
      expect(page!.recipe.title, 'З JSON-LD');
    });
  });
}
