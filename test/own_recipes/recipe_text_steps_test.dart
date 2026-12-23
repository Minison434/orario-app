import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/own_recipes/domain/recipe_text.dart';

void main() {
  const long = 'Сіль та чорний мелений перець за смаком';

  test('a long line without an amount does not push the following ingredients into steps', () {
    final r = parseRecipeText('Інгредієнти:\n200 г борошна\n$long\n100 г арахісу\n', const {});
    expect(r.lines.map((l) => l.name), ['борошна', 'арахісу']);
    expect(r.skipped, [long]);
    expect(r.steps, isEmpty);
  });

  test('a step-like long line is skipped when ingredients follow it', () {
    final r = parseRecipeText(
      'Інгредієнти:\n200 г борошна\nДодайте улюблені спеції та трохи зелені.\n2 ст. л. арахісової пасти',
      const {},
    );
    expect(r.lines.length, 2);
    expect(r.skipped, ['Додайте улюблені спеції та трохи зелені.']);
    expect(r.steps, isEmpty);
  });

  test('a unit abbreviation is not sentence punctuation', () {
    final r = parseRecipeText(
      'Інгредієнти:\n200 г борошна\nТрохи рослинної олії, ст. л. або дві для форми\n100 г арахісу',
      const {},
    );
    expect(r.lines.length, 2);
    expect(r.skipped.length, 1);
  });

  test('a later numbered or step-like line does not count as an ingredient', () {
    final r = parseRecipeText(
      'Інгредієнти:\n200 г борошна\nЗмішайте борошно з водою до гладкості\nВаріть 10 хвилин на вогні 2',
      const {},
    );
    expect(r.lines.length, 1);
    expect(r.steps.first, 'Змішайте борошно з водою до гладкості');
  });

  test('looks like a step: a number, punctuation or an imperative verb', () {
    for (final line in [
      '1. Борошно з водою та яйцями у глибокій мисці',
      '1) Борошно з водою та яйцями у глибокій мисці',
      'Тісто має вийти гладким і дуже еластичним!',
      'Тісто готове. Далі формуємо з нього кульки',
      'Наріжте всі овочі невеликими кубиками',
      'Потім поставте форму в гарячу духовку',
      'Відваріть картоплю в підсоленій воді до готовності',
    ]) {
      final r = parseRecipeText('Інгредієнти:\n200 г борошна\n$line', const {});
      expect(r.steps.length, 1, reason: line);
      expect(r.skipped, isEmpty, reason: line);
    }
    final r = parseRecipeText('Інгредієнти:\n200 г борошна\n$long', const {});
    expect(r.steps, isEmpty);
    expect(r.skipped, [long]);
  });

  test('a steps header ends the lookahead', () {
    final r = parseRecipeText(
      'Інгредієнти:\n200 г борошна\nЗмішайте все в одній великій мисці.\nПриготування:\n2 години тушкуйте',
      const {},
    );
    expect(r.steps, ['Змішайте все в одній великій мисці.', '2 години тушкуйте']);
  });

  test('no headers: the same rule, and lines that are not steps go to skipped', () {
    final r = parseRecipeText('Салат\n$long\nДо столу\n200 г арахісу\nНаріжте всі овочі невеликими кубиками.', const {});
    expect(r.title, 'Салат');
    expect(r.lines.single.name, 'арахісу');
    expect(r.skipped, [long, 'До столу']);
    expect(r.steps, ['Наріжте всі овочі невеликими кубиками.']);
  });

  test('an ingredient line that ends with a period is an ingredient, not a step', () {
    final r = parseRecipeText(
      'Салат\nТісто має вийти гладким і дуже еластичним.\n200 г арахісу.',
      const {},
    );
    expect(r.title, 'Салат');
    expect(r.lines.map((l) => l.name), ['арахісу']);
    expect(r.steps, isNot(contains('200 г арахісу.')));
    expect(r.steps, isEmpty);
  });

  test('a line that is only a link is ignored', () {
    final r = parseRecipeText(
      'Салат\nhttps://www.tiktok.com/@kuhar/video/7300000000000000000\nІнгредієнти:\n'
      'http://example.com/recipes/a-very-long-address\n200 г борошна\nПриготування:\nhttps://a.bc/d\nНаріжте.',
      const {},
    );
    expect(r.title, 'Салат');
    expect(r.skipped, isEmpty);
    expect(r.steps, ['Наріжте.']);
    expect(parseRecipeText('https://a.bc/d', const {}).isEmpty, isTrue);
  });

  test('short steps without a header: numbering that starts over, or a cooking verb', () {
    final numbered = parseRecipeText('Млинці\n300 г борошна\n500 мл молока\n1. Змішати.\n2. Смажити 2 хвилини.', const {});
    expect(numbered.lines, hasLength(2));
    expect(numbered.steps, ['Змішати.', 'Смажити 2 хвилини.']);
    expect(numbered.skipped, isEmpty);
    expect(parseRecipeText('Млинці\n300 г борошна\nЗмішайте все.\nСмажте.', const {}).steps, ['Змішайте все.', 'Смажте.']);
  });

  test('a numbered ingredient list does not turn into steps', () {
    final r = parseRecipeText('Млинці\n1. 300 г борошна\n2. 500 мл молока\n3. Сіль', const {});
    expect(r.steps, isEmpty);
    expect(r.lines, hasLength(2));
    expect(r.skipped, ['Сіль']);
    final first = parseRecipeText('Млинці\n1. Сіль\n2. 500 мл молока', const {});
    expect(first.steps, isEmpty);
  });
}
