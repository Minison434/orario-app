import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/recipes/domain/recipe_share_text.dart';

void main() {
  test('a full recipe', () {
    final text = recipeShareText(
      title: 'Млинці',
      servings: 4,
      minutes: 30,
      ingredients: ['Борошно: 300 г', 'Молоко: 500 мл'],
      steps: ['Змішайте все.', 'Смажте.'],
    );
    expect(
      text,
      'Млинці\n'
      '4 порції · 30 хв\n'
      '\n'
      'Інгредієнти:\n'
      '• Борошно: 300 г\n'
      '• Молоко: 500 мл\n'
      '\n'
      'Приготування:\n'
      '1. Змішайте все.\n'
      '2. Смажте.',
    );
  });

  test('servings use the Ukrainian plural', () {
    String head(int n) => recipeShareText(title: 'A', servings: n, minutes: 5, ingredients: const [], steps: const [])
        .split('\n')[1];
    expect(head(1), '1 порція · 5 хв');
    expect(head(2), '2 порції · 5 хв');
    expect(head(4), '4 порції · 5 хв');
    expect(head(5), '5 порцій · 5 хв');
    expect(head(11), '11 порцій · 5 хв');
    expect(head(21), '21 порція · 5 хв');
    expect(head(22), '22 порції · 5 хв');
  });

  test('empty sections are left out', () {
    final text = recipeShareText(title: 'Чай', servings: 1, minutes: 5, ingredients: ['Чай: 2 г'], steps: const []);
    expect(text, 'Чай\n1 порція · 5 хв\n\nІнгредієнти:\n• Чай: 2 г');
    final onlySteps = recipeShareText(title: 'Х', servings: 2, minutes: 10, ingredients: const [], steps: ['Зробіть.']);
    expect(onlySteps, 'Х\n2 порції · 10 хв\n\nПриготування:\n1. Зробіть.');
  });

  test('blank lines are skipped and numbering follows the kept steps', () {
    final text = recipeShareText(
      title: 'Т',
      servings: 2,
      minutes: 10,
      ingredients: ['  ', 'Сіль: 1 г', ''],
      steps: ['', 'Перший.', '   ', 'Другий.'],
    );
    expect(text, contains('• Сіль: 1 г'));
    expect(text, isNot(contains('•  ')));
    expect(text, contains('1. Перший.'));
    expect(text, contains('2. Другий.'));
  });

  test('a time of an hour or more is written with hours', () {
    String head(int m) =>
        recipeShareText(title: 'A', servings: 2, minutes: m, ingredients: const [], steps: const []).split('\n')[1];
    expect(head(59), '2 порції · 59 хв');
    expect(head(60), '2 порції · 1 год');
    expect(head(90), '2 порції · 1 год 30 хв');
    expect(head(125), '2 порції · 2 год 5 хв');
  });

  test('a title is trimmed; nothing at all gives just the title and the line', () {
    final text = recipeShareText(title: '  Борщ  ', servings: 3, minutes: 40, ingredients: const [], steps: const []);
    expect(text, 'Борщ\n3 порції · 40 хв');
  });
}
