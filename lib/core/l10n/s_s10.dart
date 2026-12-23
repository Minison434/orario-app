import '../../features/collections/domain/recipe_collection.dart';

/// Ukrainian strings of the collections screens.
abstract final class SS10 {
  static const savedTitle = 'Хочу приготувати';
  static const newCollection = 'Нова колекція';
  static const emptyTitle = 'Зберіть свої полиці';
  static const emptyMessage = '«На свята», «Дітям», «Швидкі вечері»';

  static const renameTitle = 'Змінити колекцію';
  static const nameLabel = 'Назва';
  static const colorLabel = 'Колір';
  static const iconLabel = 'Значок';
  static const create = 'Створити';
  static const save = 'Зберегти';

  static const recipeNotFound = 'Рецепт не знайдено';
  static const back = 'Назад';

  static const emptyName = 'Введіть назву колекції';
  static const nameTooLong = 'Назва задовга: не більше 40 знаків';
  static const duplicateName = 'Колекція з такою назвою вже є';
  static const tooManyCollections =
      'Уже 50 колекцій. Видаліть зайву, щоб додати нову';
  static const collectionFull = 'У колекції вже 500 рецептів';
  static const notFound = 'Цю колекцію вже видалено';
  static const invalidRecipe = 'Цей рецепт не можна додати в колекцію';
  static const saveFailed = 'Не вдалося зберегти. Спробуйте ще раз';

  static const actions = 'Дії';
  static const edit = 'Змінити';
  static const reorder = 'Упорядкувати';
  static const delete = 'Видалити';
  static const done = 'Готово';
  static const moveUp = 'Вище';
  static const moveDown = 'Нижче';
  static const drag = 'Перетягнути';
  static const removeFrom = 'Прибрати з колекції';
  static const removed = 'Рецепт прибрано з колекції';
  static const undo = 'Повернути';

  static const deleteTitle = 'Видалити колекцію?';
  static const deleteMessage = 'Рецепти залишаться в каталозі';
  static const cancel = 'Скасувати';
  static const deleted = 'Колекцію видалено';

  static const collectionNotFound = 'Колекцію не знайдено';
  static const toCollections = 'До колекцій';
  static const addFromCatalog = 'Додайте рецепти з каталогу';
  static const toRecipes = 'До рецептів';

  /// Names of the offered colours, in the order of the cloth tones.
  static const colorNames = [
    'Вохра',
    'Вершковий',
    'Зелений',
    'Лляний',
    'Рожевий',
    'Сизий',
  ];

  /// Name of an icon choice for a key of `collectionIconKeys`.
  static String iconName(String key) => switch (key) {
        'heart' => 'Серце',
        'star' => 'Зірка',
        'soup' => 'Суп',
        'salad' => 'Салат',
        'cake' => 'Торт',
        'breakfast' => 'Сніданок',
        'fire' => 'Вогонь',
        _ => 'Книга',
      };

  static String error(CollectionError error) => switch (error) {
        CollectionError.emptyName => emptyName,
        CollectionError.nameTooLong => nameTooLong,
        CollectionError.duplicateName => duplicateName,
        CollectionError.tooManyCollections => tooManyCollections,
        CollectionError.collectionFull => collectionFull,
        CollectionError.notFound => notFound,
        CollectionError.invalidRecipe => invalidRecipe,
      };

  /// "1 рецепт", "3 рецепти", "11 рецептів".
  static String recipeCount(int n) {
    final tens = n % 100;
    final ones = n % 10;
    final word = tens >= 11 && tens <= 14
        ? 'рецептів'
        : ones == 1
            ? 'рецепт'
            : ones >= 2 && ones <= 4
                ? 'рецепти'
                : 'рецептів';
    return '$n $word';
  }
}
