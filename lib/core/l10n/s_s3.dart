/// User texts of the S3 package (recipe cards and the recipe catalog).
abstract final class SS3 {
  static const demo = 'демо';

  static const searchHint = 'Страва, продукт';
  static const clearSearch = 'Очистити пошук';

  static String queue(int n) => 'Збережені · $n';
  static const quickTime = 'До 20 хв';
  static const quickPrice = 'До 40 грн';
  static const quickProtein = 'Багато білка';
  static const quickOwn = 'Мої';
  static const filters = 'Фільтри';
  static String filtersOn(int n) => 'Фільтри · $n';

  static const withoutHidden = 'Без прихованих';

  static String collections(int n) => 'Колекції · $n';
  static const all = 'Усі';
  static const fewer = 'Менше';

  static const saveFailed = 'Не вдалося зберегти. Спробуйте ще раз';

  static String allRecipes(int n) => 'Усі рецепти · $n';
  static String found(int n) => 'Знайдено · $n';
  static const sortNewest = 'Нещодавні';
  static const sortCheaper = 'Дешевші';

  static const queueEmpty = "Збережіть рецепт закладкою, і він з'явиться тут";
  static const tryOther = 'Спробуйте інший запит або приберіть фільтри.';
}
