/// Ukrainian strings of the shopping screen.
abstract final class SS6 {
  static const planEmptyTitle = "Список з'явиться з плану";
  static const allBought = 'Усе куплено';
  static const quickAddHint = 'Додати: молоко, хліб, 10 яєць';
  static const quickAddButton = 'Додати у список';
  static String added(int n) => 'Додано: $n';
  static String addFailed(int n) => 'Не вдалося додати: $n. Решта залишилась у полі';
  static const saveFailed = 'Не вдалося зберегти. Спробуйте ще раз';
  static const marksFailed = 'Не вдалося прочитати відмітки «куплено»';
  static String boughtBlock(int n) => 'Куплено · $n';
  static const restore = 'Повернути';

  static const pantryTitle = 'Є вдома';
  static String pantryBlock(int n) => 'Є вдома · $n';
  static const pantryEdit = 'Змінити';
  static String pantryMoved(String name) => '«$name» у списку покупок';

  static const periodToday = 'Сьогодні';
  static const periodWeek = 'Тиждень';
  static const periodNextWeek = 'Наступний';
  static const periodMonth = 'Місяць';

  static const approximateSum = 'Орієнтовна сума';
  static const demoPrices = 'демо-ціни';
  static String cheaperBy(String sum) => 'дешевше на $sum';
  static String unpriced(int n) => 'Для $n позицій ціни немає';
  static const incompleteChosen = 'Ціни є не на всі позиції';
  static const incompleteOthers = 'В інших магазинах є ціни не на всі позиції, їх не порівнюємо';
  static const enterAddress = 'Вкажіть адресу для найближчих магазинів';

  static const details = 'Подробиці';
  static const purchase = 'Купити (цілі упаковки)';
  static const budgetDay = 'Бюджет дня';
  static const budgetWeek = 'Бюджет тижня';
  static const budgetMonth = 'Бюджет місяця';
  static const budgetLeft = 'Залишок бюджету';
  static const budgetOver = 'Понад бюджет';
  static const extrasNotCounted = 'Додане вручну в суму не входить';
  static const batchCovered = 'Купувати нічого не треба: усе вже приготували раніше';
}
