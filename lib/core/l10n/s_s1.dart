import 's_common.dart';

/// Ukrainian strings of the "Today" screen.
abstract final class SS1 {
  static String place(String city) => 'Місце: $city. Змінити';
  static String pricesOf(String city) => 'ціни: $city';

  static const heroLabel = 'Страви сьогодні';
  static String cooking(String time) => 'готувати ≈ $time';

  static String caloriesOf(String kcal, String goal) => 'Калорії: ≈ $kcal з $goal';
  static String kcalOver(String over) => 'на $over ккал більше';
  static String weekOf(String spent, String limit) => 'Тиждень: $spent з $limit грн';
  static String weekUnknown(String limit) => 'Тиждень: ${SCommon.noPrice}, бюджет $limit грн';
  static String budgetOver(String over) => 'понад бюджет на $over грн';
  static const setBudget = 'Задати бюджет';

  static const schedule = 'Розклад дня';
  static const openDay = 'Відкрити день';
  static const nothingToday = 'На сьогодні нічого не заплановано';
  static const addBreakfast = 'Додати сніданок';
  static const addLunch = 'Додати обід';
  static const addDinner = 'Додати вечерю';
  static const addSnack = 'Додати перекус';
  static const cook = 'Готувати';

  static const emptyWeekTitle = 'Тиждень ще порожній';
  static const emptyWeekText = 'Складемо меню за хвилину';
  static const planWeek = 'Скласти тиждень';

  static const addressRow = 'Вкажіть адресу, щоб бачити ближчі магазини';
  static const later = 'Пізніше';

  static const saveFailed = 'Не вдалося зберегти. Спробуйте ще раз';
  static String forDays(String days) => 'на $days';
}
