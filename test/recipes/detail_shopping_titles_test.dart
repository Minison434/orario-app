import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/recipes/presentation/detail/shopping_titles.dart';
import 'package:my_app/features/shopping/domain/extra_items.dart';

const _longRecipe = 'Борщ з бараниною та чорносливом за бабусиним рецептом';

void main() {
  group('recipeShoppingMark', () {
    test('short title is kept whole', () {
      expect(recipeShoppingMark('Борщ'), ' · Борщ');
    });

    test('long title is cut to 23 chars plus an ellipsis', () {
      final mark = recipeShoppingMark(_longRecipe);
      expect(mark, ' · Борщ з бараниною та чор…');
      expect(mark.length, 27);
    });
  });

  group('recipeShoppingTitle', () {
    test('truncation keeps quantity and mark, length <= 60', () {
      final title = recipeShoppingTitle(name: 'А' * 80, quantity: '250 г', recipeTitle: _longRecipe);
      expect(title.length, lessThanOrEqualTo(maxExtraTitle));
      expect(title.length, maxExtraTitle);
      expect(title, 'А' * 25 + '…, 250 г · Борщ з бараниною та чор…');
    });

    test('absurdly long quantity: head is cut, mark stays whole', () {
      final title = recipeShoppingTitle(name: 'Сіль', quantity: 'в' * 70, recipeTitle: 'Борщ');
      expect(title.length, maxExtraTitle);
      expect(title.startsWith('…'), isTrue);
      expect(title.endsWith(' · Борщ'), isTrue);
    });

    test('NBSP in quantity is normalised to a plain space', () {
      final title = recipeShoppingTitle(name: 'Цибуля', quantity: '2\u00A0шт', recipeTitle: 'Борщ');
      expect(title, 'Цибуля, 2 шт · Борщ');
      expect(title.contains('\u00A0'), isFalse);
    });
  });

  group('recipeShoppingItems', () {
    test('picks only items with this recipe mark', () {
      final borscht = recipeShoppingTitle(name: 'Цибуля', quantity: '2 шт', recipeTitle: 'Борщ');
      final other = recipeShoppingTitle(name: 'Цибуля', quantity: '2 шт', recipeTitle: 'Плов');
      final items = [
        ExtraItem(id: '1', title: borscht),
        ExtraItem(id: '2', title: other),
        const ExtraItem(id: '3', title: 'Хліб'),
      ];
      expect(recipeShoppingItems(items, 'Борщ').map((i) => i.id), ['1']);
    });
  });

  group('planShoppingAdd', () {
    final onion = recipeShoppingTitle(name: 'Цибуля', quantity: '2 шт', recipeTitle: 'Борщ');

    test('add when nothing from this recipe is there', () {
      expect(planShoppingAdd(const [], 'Борщ', [onion]), ShoppingPlan.add);
    });

    test('alreadyThere when the same titles are already there', () {
      final current = [ExtraItem(id: '1', title: onion)];
      expect(planShoppingAdd(current, 'Борщ', [onion]), ShoppingPlan.alreadyThere);
    });

    test('differs when the recipe is there with other titles', () {
      final current = [ExtraItem(id: '1', title: onion)];
      final carrot = recipeShoppingTitle(name: 'Морква', quantity: '1 шт', recipeTitle: 'Борщ');
      expect(planShoppingAdd(current, 'Борщ', [carrot]), ShoppingPlan.differs);
    });

    test('full when the list has no room; exactly filling it is still add', () {
      final almost = [for (var i = 0; i < 99; i++) ExtraItem(id: '$i', title: 'Хліб $i')];
      expect(planShoppingAdd(almost, 'Борщ', [onion]), ShoppingPlan.add);
      expect(planShoppingAdd(almost, 'Борщ', [onion, onion]), ShoppingPlan.full);
    });
  });
}
