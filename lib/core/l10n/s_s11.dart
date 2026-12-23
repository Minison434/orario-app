/// User-visible texts of the share card (Ukrainian).
abstract final class SS11 {
  static String perServing(String money) => '$money за порцію';
  static String fromPerServing(String money) => 'від $money за порцію';

  static String more(int n) => 'і ще $n';

  /// Month names in the nominative case, as used in "жовтень 2026".
  static const _months = [
    'січень', 'лютий', 'березень', 'квітень', 'травень', 'червень',
    'липень', 'серпень', 'вересень', 'жовтень', 'листопад', 'грудень',
  ];

  /// "жовтень 2026"
  static String monthYear(DateTime date) => '${_months[date.month - 1]} ${date.year}';

  static const demoPrices = 'демо-ціни';
  static const partlyDemo = 'частково демо';

  /// "ціни: Сільпо, жовтень 2026"
  static String priceNote(String sources, String month) => 'ціни: $sources, $month';

  static const brand = 'Orario';

  static const share = 'Поділитися';
  static const save = 'Зберегти';
  static const feed = 'Стрічка 4:5';
  static const story = 'Сторіс 9:16';
  static const showPrice = 'Показувати ціну';
  static const noPrice = 'ціни немає';
  static const saved = 'Збережено в галерею';
  static const notShared = 'Картинку не надіслано';
  static const notSaved = 'Картинку не збережено';
  static const notFound = 'Рецепт не знайдено';
  static const preview = 'Попередній перегляд картинки';
}
