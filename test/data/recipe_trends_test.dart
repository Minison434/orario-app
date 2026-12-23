import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/recipes/data/seed_parser.dart';

void main() {
  test('a bad video link in the seed fails loudly', () {
    const bad = '[{"id":"x","title":"X","servings":1,"minutes":5,"video":"http://example.com/v",'
        '"ingredients":[{"id":"salt","amount":1,"unit":"g"}],"steps":["a"]}]';
    expect(() => parseRecipes(bad), throwsFormatException);
  });
}
