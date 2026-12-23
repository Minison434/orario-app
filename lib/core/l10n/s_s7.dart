import 'strings.dart';

/// Texts of adding a recipe from a link or from text (Ukrainian, user-facing).
abstract final class SS7 {
  static const chooseLink = 'З посилання на сайт';
  static const chooseLinkNote = 'Візьмемо рецепт зі сторінки';
  static const chooseText = 'З тексту';
  static const chooseTextNote = 'Вставте скопійований рецепт';
  static const chooseManual = 'Вручну';
  static const chooseManualNote = 'Заповніть рецепт самі';
  static const videoNote = 'Відео з TikTok чи Instagram збережемо посиланням';
  static const knownNote = 'Без ціни; калорії та алергени з довідника';

  static const linkLabel = 'Посилання на рецепт';
  static const linkHint = 'https://...';
  static const textLabel = 'Текст рецепта';
  static const pasteClipboard = 'Вставити з буфера';
  static const parse = 'Розібрати';
  static const pasteTextInstead = 'Вставити текст';

  static const leaveAsk = 'Вийти без збереження?';
  static const stay = 'Залишитися';
  static const leave = 'Вийти';

  static String videoLine(String url) => 'Відео: $url';
  static const videoKept = 'Відео збережено як посилання. Текст рецепта вставте з опису.';
  static const notParsed = 'Не змогли розібрати. Додайте вручну.';
  static const pastedText = 'Вставлений текст';

  static const previewTitle = 'Перевірте рецепт';
  static String fromSite(String host) => 'З сайту $host';
  static const fromSiteUnknown = 'З сайту';
  static const fromText = 'З вашого тексту';
  static const fromVideo = 'З відео';
  static String servings(int n) {
    final tens = n % 100, ones = n % 10;
    if (ones == 1 && tens != 11) return '$n порція';
    if (ones >= 2 && ones <= 4 && (tens < 12 || tens > 14)) return '$n порції';
    return '$n порцій';
  }

  static String minutes(int n) => formatMinutes(n);
  static String notStated(String value) => '$value, орієнтовно';
  static const ingredients = 'Інгредієнти';
  static const pickProduct = 'Обрати';
  static const unpricedNote = 'Збережуться без ціни';
  static const skippedTitle = 'Не розпізнали';
  static const skippedNote = 'Не увійдуть у рецепт, доки не додасте їх у редакторі';
  static const steps = 'Кроки';
  static const stepsNote = 'Кроки зберігаються лише на цьому пристрої.';
  static const save = 'Зберегти';
  static const edit = 'Редагувати';
  static const alreadySaved = 'Цей рецепт уже збережено';
  static const openRecipe = 'Відкрити рецепт';
  static const saveFailed = 'Не вдалося зберегти. Спробуйте ще раз.';

  static String pickFor(String name) => 'Для «$name»';
  static const keepNoPrice = 'Залишити без ціни';
  static const similar = 'Схожі';

  static const more = 'Додатково';
  static const photoNote = 'Фото лишається на вашому пристрої';
  static const add = 'Додати';
  static const dismissLine = 'Прибрати рядок';
  static String linesNotShown(int n) {
    final tens = n % 100, ones = n % 10;
    var word = 'рядків';
    if (ones == 1 && tens != 11) word = 'рядок';
    if (ones >= 2 && ones <= 4 && (tens < 12 || tens > 14)) word = 'рядки';
    return 'Ще $n $word не показано';
  }
  static const removeProduct = 'Прибрати продукт';
  static const removeStep = 'Прибрати крок';
  static const mealsTitle = 'Коли їсти';
  static const notFound = 'Рецепт не знайдено';
  static const vesselTitle = 'Посуд';

  /// The name of a vessel by the name of its value.
  static String vessel(String value) => switch (value) {
        'bowl' => 'Миска',
        'plate' => 'Тарілка',
        'pan' => 'Сковорода',
        'board' => 'Дошка',
        'bakingDish' => 'Форма для запікання',
        'pot' => 'Каструля',
        _ => 'Склянка',
      };
}
