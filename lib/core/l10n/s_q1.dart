/// User-visible texts moved out of presentation code (Ukrainian).
abstract final class SQ1 {
  // Recipe categories.
  static const categoryHome = 'Домашні страви';
  static const categoryUkrainian = 'Українська кухня';
  static const categoryBurgers = 'Бургери';
  static const categoryJapanese = 'Японська кухня';
  static const categoryChinese = 'Китайська кухня';
  static const categoryItalian = 'Італійська кухня';
  static const categoryBreakfast = 'Сніданки';
  static const categorySoups = 'Супи';
  static const categorySalads = 'Салати';
  static const categorySandwiches = 'Бутерброди та сендвічі';
  static const categorySnacks = 'Закуски';
  static const categorySides = 'Гарніри';
  static const categoryDesserts = 'Десерти та випічка';
  static const categoryPrep = 'Заготовки';
  static const categoryTrends = 'Тренди з відео';

  // Dates: weekdays and months.
  static const weekdaysShort = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Нд'];

  static const weekdaysFull = [
    'Понеділок',
    'Вівторок',
    'Середа',
    'Четвер',
    "П'ятниця",
    'Субота',
    'Неділя',
  ];

  static const monthsNominative = [
    'Січень', 'Лютий', 'Березень', 'Квітень', 'Травень', 'Червень',
    'Липень', 'Серпень', 'Вересень', 'Жовтень', 'Листопад', 'Грудень',
  ];

  static const monthsGenitive = [
    'січня', 'лютого', 'березня', 'квітня', 'травня', 'червня',
    'липня', 'серпня', 'вересня', 'жовтня', 'листопада', 'грудня',
  ];

  // Prices.
  static const demoSource = 'демо';

  /// "демо-ціна, `<date>`"
  static String demoPrice(String date) => 'демо-ціна, $date';

  /// "частина цін демо, `<date>`"
  static String partDemo(String date) => 'частина цін демо, $date';

  /// "ціни орієнтовні, `<date>`"
  static String approximate(String date) => 'ціни орієнтовні, $date';

  // Currency.
  static const uah = 'грн';

  // Store chains.
  static const silpo = 'Сільпо';
  static const fora = 'Фора';
  static const novus = 'Novus';
  static const atb = 'АТБ';

  /// ", страв: N" after a day label in the month view.
  static String dishesSuffix(int n) => ', страв: $n';

  /// Vessel size in centimetres: "28 см".
  static String cm(int n) => '$n см';

  /// Vessel volume in litres: "3 л".
  static String liters(String n) => '$n л';
}
