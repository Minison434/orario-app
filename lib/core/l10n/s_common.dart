/// Ukrainian strings of the shared components.
abstract final class SCommon {
  static const retry = 'Спробувати ще';
  static const somethingWrong = 'Щось пішло не так. Спробуйте ще раз.';
  static const nothingYet = 'Тут поки порожньо';
  static const loading = 'Завантаження';

  static const noPrice = 'ціни немає';
  static const bestPrice = 'найвигідніше';
  static const demoPrice = 'демо-ціна';
  static const approx = '≈ ';

  static const increase = 'Збільшити';
  static const decrease = 'Зменшити';

  static const expand = 'Розгорнути';
  static const collapse = 'Згорнути';
  static const calculation = 'Розрахунок';

  static const now = 'зараз';

  static String price(String value) => 'Ціна $value';

  static String overBy(String value) => 'понад бюджет на $value';
}
