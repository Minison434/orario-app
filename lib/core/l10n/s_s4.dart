/// User-visible strings of step 4 (Ukrainian).
abstract final class SS4 {
  static const shareAsPicture = 'Картинкою';
  static const shareAsText = 'Текстом';
  static const more = 'Ще';
  static const toCollection = 'У колекцію';
  static const toPlan = 'У план';
  static const addedToPlan = 'Додано в план';
  static const undo = 'Повернути';
  static const gone = 'Рецепта вже немає';
  static const toRecipes = 'До рецептів';
  static const toShopping = 'У список покупок';
  static const addedToShopping = 'Продукти додано в «Додатково»';
  static const alreadyInShopping = 'Ці продукти вже є в «Додатково»';
  static const differsInShopping = 'Продукти цього рецепта вже є в «Додатково»';
  static const replace = 'Замінити';
  static const shoppingFull = 'У списку замало місця';
  static const saveFailed = 'Не вдалося зберегти';
  static String wholeDish(String sum) => 'Уся страва $sum';
  static const nutrition = 'Поживна цінність';
  static const perPortion = 'На порцію';
  static const per100g = 'На 100 г';
  static const kcal = 'ккал';
  static const protein = 'білки';
  static const fat = 'жири';
  static const carbs = 'вуглеводи';
  static String atLeast(String v) => 'від $v';

  /// What is left of a budget when the spent sum is a lower bound.
  static String atMost(String value) => 'до $value';
  static const lowerBound = 'Це мінімум: даних не вистачає';
  static const noData = 'немає даних';
  static const noWeight = 'Вага частини продуктів невідома, тому на 100 г порахувати не можна.';
  static const approxNote = 'Орієнтовно, не медична порада';
  static String grams(String v) => '$v г';
  static const allergensUnchecked = 'Алергени не перевірено: у рецепті є ваші власні продукти';
  static const allergensUnreadLines = 'Алергени не перевірено: є нерозпізнані рядки';
  static const planRecipeGone = 'Рецепта вже немає';
  static const ownRecipe = 'свій';
  static const portions = 'Порції';
}
