import '../money/money_format.dart';
/// Ukrainian strings of budget, family, food, portion and place screens.
abstract final class SS9b {
  static const saveFailed = 'Не вдалося зберегти. Спробуйте ще раз';
  static const readFailed = 'Не вдалося прочитати налаштування';
  static const goalAdultsOnly = 'Зміна калорій діє лише на дорослих і літніх';
  static const guideNote = 'Орієнтовно, не медична порада';

  // Budget
  static const currency = 'грн';
  static const thisWeek = 'Цей тиждень';
  static String planned(String sum) => 'Заплановано $sum';
  static const missingPrices = 'Сума неповна';
  static const removeBudgetAction = 'Прибрати бюджет';
  static const countFailed = 'Не вдалося порахувати покупки за планом';
  static const removeBudgetTitle = 'Прибрати бюджет?';
  static const removeBudgetBody = 'Суму бюджету буде видалено. План і покупки залишаться.';
  static const historyTitle = 'Минулі тижні';
  static const historyEmpty = 'За минулі тижні плану ще немає';
  static const historyNote = 'Порівняно з теперішнім бюджетом';
  static const legendPlan = 'план';
  static const legendBudget = 'бюджет';
  static const incomplete = 'неповна';
  static String overBy(String sum) => 'перевищення на $sum';
  static String weekSpoken(String from, String to, String plan, String budget) =>
      'Тиждень з $from по $to: план $plan, бюджет $budget';

  // Family
  static const familyEmptyTitle = 'Для кого готуєте?';
  static String familyLine(String portions, int kcal) => 'Разом $portions · ${groupedInt(kcal)} ккал на день';
  static const familyNote = 'Орієнтовно, не медична порада';
  static const selfHint = 'Порція з профілю «Моя порція»';
  static const deleteMemberTitle = 'Видалити з сім\'ї?';
  static String deleteMemberBody(String name) => '$name: порцію й калорії буде прибрано з розрахунків.';

  // Food
  static String allergensLine(String list) => 'Алергени: $list';
  static const noAllergens = 'немає';
  static String equipmentLine(String value) => 'Техніка: $value';
  static const allEquipmentOn = 'усе';
  static String countOf(int n, int total) => '$n з $total';

  // Portion
  static const portionIntro = 'Повзунком підберіть свою порцію';
  static String average(int percent) => 'У середньому $percent%';

  // Place
  static const addressHint = 'Адреса: місто, вулиця, дім';
  static const locationShort = 'Читаємо один раз, зберігаємо лише на телефоні';
  static const addressNote = 'Пошук адреси може звертатися до Google. '
      'Координати магазинів: © OpenStreetMap contributors';
  static const pickCity = 'Обрати місто';
  static const cityNote = 'Магазини покажемо біля центру міста';
  static const placeReadFailed = 'Не вдалося прочитати збережену адресу';
}
