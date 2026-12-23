import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/step_ingredients.dart';

/// Names as in assets/seed/ingredients.json; 'poppy' is made up.
const _names = {
  'beet': 'Буряк',
  'carrot': 'Морква',
  'onion': 'Цибуля',
  'spring_onion': 'Цибуля зелена',
  'sunflower_oil': 'Олія соняшникова',
  'salt': 'Сіль',
  'egg': 'Яйця',
  'apple': 'Яблука',
  'mushrooms': 'Печериці',
  'frozen_peas': 'Горошок заморожений',
  'oats': 'Вівсяні пластівці',
  'tomato_paste': 'Томатна паста',
  'bell_pepper': 'Перець болгарський',
  'black_pepper': 'Перець чорний мелений',
  'poppy': 'Мак',
  'pasta': 'Макарони',
  'potato': 'Картопля',
  'cheese': 'Сир твердий',
  'honey': 'Мед',
  'bread': 'Хліб',
};

List<String> _find(String text, List<String> ids) => [
      for (final line in stepIngredients(
        text,
        [for (final id in ids) RecipeIngredient(ingredientId: id, quantity: Quantity.of(1, Unit.g))],
        _names,
      ))
        line.ingredientId,
    ];

void main() {
  const cases = <(String, List<String>, List<String>)>[
    ('Натріть буряк.', ['beet'], ['beet']),
    ('Додайте моркву.', ['carrot'], ['carrot']),
    ('Посмажте з цибулею.', ['onion'], ['onion']),
    ('Розігрійте трохи олії.', ['sunflower_oil'], ['sunflower_oil']),
    ('Додайте солі.', ['salt'], ['salt']),
    ('Приправте сіллю.', ['salt'], ['salt']),
    ('Розбийте 3 яєць.', ['egg'], ['egg']),
    ('Наріжте яблуко.', ['apple'], ['apple']),
    ('Додайте гриби.', ['mushrooms'], ['mushrooms']),
    ('Всипте горох.', ['frozen_peas'], ['frozen_peas']),
    ('Всипте пластівці.', ['oats'], ['oats']),
    ('Додайте томатну пасту.', ['tomato_paste', 'pasta'], ['tomato_paste']),
    ('Наріжте цибулю.', ['spring_onion', 'onion'], ['onion']),
    ('Посипте зелену цибулю.', ['onion', 'spring_onion'], ['spring_onion']),
    ('Додайте перець.', ['bell_pepper', 'black_pepper'], ['bell_pepper', 'black_pepper']),
    ('Наріжте сільський хліб.', ['salt'], []),
    ('Всипте маку.', ['poppy', 'pasta'], ['poppy']),
    ('Зваріть макарони.', ['poppy', 'pasta'], ['pasta']),
    ('Додайте сирої картоплі.', ['cheese', 'potato'], ['potato']),
    ('Полийте медовий соус.', ['honey'], []),
    ('Влийте воду.', ['beet', 'salt', 'honey', 'onion'], []),
    // Ordered by the first mention, each line once.
    ('Моркву й буряк змішайте, моркву посоліть сіллю.', ['salt', 'beet', 'carrot'], ['carrot', 'beet', 'salt']),
  ];

  for (final (text, ids, expected) in cases) {
    test('$text $ids', () => expect(_find(text, ids), expected));
  }
}
