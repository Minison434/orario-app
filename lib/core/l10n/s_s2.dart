import '../money/money_format.dart';

/// Strings of the redesigned "Plan" screen.
abstract final class SS2 {
  static const undo = 'Повернути';
  static const saveFailed = 'Не вдалося зберегти. Спробуйте ще раз';
  static const viewOnly = 'лише перегляд';
  static const more = 'Ще дії';
  static const copyWeek = 'Копіювати тиждень';
  static const saveTemplate = 'Зберегти як шаблон';
  static const templates = 'Шаблони';
  static const clearWeek = 'Очистити тиждень';
  static const clearWeekTitle = 'Очистити тиждень?';
  static String clearWeekDates(String dates) => 'Усі страви тижня $dates зникнуть з плану';
  static const daysPassed = 'Нічого додавати: ці дні вже минули';
  static const clear = 'Очистити';
  static const weekCleared = 'Тиждень очищено';
  static const today = 'Сьогодні';
  static const todayBadge = 'сьогодні';

  /// "Заплановано 11 з 21 прийому": after "з" the genitive is used.
  static String plannedMeals(int planned, int total) =>
      'Заплановано ${mealsCount(planned, total)}';

  static String mealsCount(int planned, int total) {
    final one = total % 10 == 1 && total % 100 != 11;
    return '$planned з $total ${one ? 'прийому' : 'прийомів'}';
  }

  /// The line above the plan. The sums come with "грн".
  static String overBudget(String over) => 'понад бюджет на $over';
  static const withinBudget = 'у межах бюджету';
  static String buyFor(String sum) => 'Купити на $sum';
  static String buySum(String sum) => 'Купити\u00a0$sum';

  /// "ще 1 прийом порожній", "ще 2 прийоми порожні", "ще 5 прийомів порожні".
  static String emptyMeals(int n) {
    final mod10 = n % 10;
    final mod100 = n % 100;
    if (mod10 == 1 && mod100 != 11) return 'ще $n прийом порожній';
    final few = mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14);
    return 'ще $n ${few ? 'прийоми' : 'прийомів'} порожні';
  }

  static const wantToCook = 'Хочу приготувати';

  static const dishAdded = 'Страву додано';
  static const dishRemoved = 'Страву прибрано';
  static const batchPlanned = 'Заплановано на кілька днів';
  static const portionsAdjusted = 'Порції оновлено';
  static const portions = 'Порції';
  static const dishActions = 'Дії зі стравою';
  static String portionsSpoken(String portions) => 'Порції: $portions, змінити';
  static const addBreakfast = 'Додати сніданок';
  static const addLunch = 'Додати обід';
  static const addDinner = 'Додати вечерю';
  static const addSnack = 'Додати перекус';
  static String invite(String meal) => '+ ${meal.toLowerCase()}';
  static String pastDays(String days) => 'Минулі дні: $days';
  static String pastDaysSpoken(String days, int planned, int total) =>
      '${pastDays(days)}. ${plannedMeals(planned, total)}';
  static const emptyWeekTitle = 'Заплануйте тиждень';
  static const autoFill = 'Скласти тиждень';
  static const chooseTemplate = 'Обрати шаблон';

  static String receiptTitle(String dishes, String purchase) =>
      'Страви $dishes · купити $purchase';
  static const dishes = 'Страви';
  static String dishesTitle(String sum) => '$dishes $sum';

  static String _grouped(int n) => '$n'.replaceAllMapped(
        RegExp(r'\d(?=(\d{3})+$)'),
        (m) => '${m[0]}$thousandsSeparator',
      );

  static const autoPlanAgain = 'Скласти заново';

  /// "Замінити 1 страву у плані", "Замінити 3 страви у плані".
  static String autoPlanReplaces(int n) => 'Замінити ${autoPlanDishCount(n)} у плані';

  /// "1 страва", "2 страви", "15 страв".
  static String autoPlanDishCount(int n) {
    final mod10 = n % 10;
    final mod100 = n % 100;
    final word = (mod10 == 1 && mod100 != 11)
        ? 'страва'
        : (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14))
            ? 'страви'
            : 'страв';
    return '$n $word';
  }

  static String autoPlanSummary(int dishes, String purchase) =>
      '${autoPlanDishCount(dishes)} · купити\u00a0$purchase';
  static String autoPlanKcal(int kcal, int goal) =>
      '≈ ${_grouped(kcal)} ккал на день з ${_grouped(goal)}';
  static const autoPlanWithinBudget = 'Вкладається в бюджет';
  static String autoPlanOverBudget(String over) => 'Понад бюджет на $over';
  static const autoPlanIncomplete = 'Сума неповна';
  static const autoPlanSwap = 'Замінити';
  static const autoPlanNoSwap = 'Іншої страви за вашими налаштуваннями немає';

  static const filters = 'Фільтри';
  static String hiddenCount(int hidden) => 'Сховано: $hidden · Показати';
  static const hiddenShowingAll = 'Показані всі · Сховати';
  static const pickerLeftovers = 'Із залишків';
  static const pickerNoSaved = 'Тут будуть страви, які ви відклали закладкою';
  static const pickerNoLeftovers = 'Із залишків поки нічого приготувати';
  static const pickerNoPrice = 'ціни немає';

  static const copy = 'Скопіювати';
  static String copyFrom(String week) => 'Звідки: $week';
  static const copyTo = 'Куди';
  static const fillEmpty = 'Лише у вільні місця';
  static const replaceAll = 'Замінити все на тому тижні';
  static const weekHasNothing = 'На цьому тижні ще нічого немає';
  static String copiedDishes(int n) => 'Скопійовано страв: $n';
  static const nothingToAdd = 'Нічого додавати: вільних місць немає';
  static const nothingToAddShort = 'Нічого додавати';

  static const templateName = 'Назва шаблону';
  static const templateBadName = 'Вкажіть назву';
  static const tooManyTemplates = 'Шаблонів уже забагато. Видаліть зайві';
  static const templateSaved = 'Шаблон збережено';
  static const apply = 'Застосувати';
  static const templateApplied = 'Шаблон застосовано';
  static String skippedDishes(int n) => 'пропущено страв: $n';
  static const templateActions = 'Дії з шаблоном';
  static const rename = 'Перейменувати';
  static const delete = 'Видалити';
  static const deleteTemplateTitle = 'Видалити шаблон?';
  static const noTemplates =
      'Шаблонів поки немає. Заплануйте тиждень і збережіть його як шаблон';
}
