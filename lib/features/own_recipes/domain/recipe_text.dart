import '../../../core/units/quantity.dart';
import 'ingredient_line.dart';
import 'own_recipe.dart';

/// One ingredient read from pasted text. [ingredientId] is a catalog id, or null when the
/// product is not in the catalog (the form then makes a product of one's own from [name]).
class ImportedLine {
  const ImportedLine({required this.name, required this.amount, required this.unit, this.ingredientId});

  final String name;
  final double amount;
  final Unit unit;
  final String? ingredientId;
}

/// A recipe read from pasted text (a title, ingredient lines and steps).
class ImportedRecipe {
  const ImportedRecipe({this.title, this.lines = const [], this.steps = const [], this.skipped = const []});

  final String? title;
  final List<ImportedLine> lines;
  final List<String> steps;

  /// Lines of the ingredient section that could not be read (for example "сіль за смаком").
  final List<String> skipped;

  bool get isEmpty => title == null && lines.isEmpty && steps.isEmpty;
}

Unit _unitOf(String code) => switch (code) {
      'g' => Unit.g,
      'ml' => Unit.ml,
      'tsp' => Unit.tsp,
      'tbsp' => Unit.tbsp,
      _ => Unit.pcs,
    };

// (Dart's \b does not understand Cyrillic, so the headers are matched as whole lines.)
final _ingredientsHeader = RegExp(r'^(?:інгредієнти|склад|продукти|вам знадобиться|знадобиться)\s*:?\s*$', caseSensitive: false);
final _stepsHeader = RegExp(
  r'^(?:приготування|спосіб приготування|як приготувати|кроки|рецепт|інструкція|процес)\s*:?\s*$',
  caseSensitive: false,
);

// Longest title taken from the first line of the text.
const _maxTitle = maxTitleLength;

String _normalize(String s) =>
    s.toLowerCase().replaceAll('’', "'").replaceAll('\u02BC', "'").replaceAll(RegExp(r"[^\p{L}\p{N}' ]", unicode: true), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

// Words are compared folded: є is е and ґ is г (the search passes folded words too).
String _fold(String s) => s.replaceAll('є', 'е').replaceAll('ґ', 'г');

// Inflection endings after a common stem (folded).
const _endings = {
  '', 'а', 'я', 'у', 'ю', 'и', 'і', 'ї', 'е', 'о', 'ь', 'ам', 'ям', 'ах', 'ях', 'ом', 'ем', 'ів', 'їв', 'ей', 'ою',
  'ею', 'ями', 'ами', 'ий', 'ій', 'их', 'іх', 'ої', 'еї', 'ім', 'им', 'ими', 'іми', 'ого', 'ому',
  'ього', 'ьої', 'ы', 'ый', 'ая', 'ое', 'ые', 'ых', 'ую', 'ой', 'ью', 'ов',
};

// Endings that only make an adjective or noun from a neutral stem.
const _extraEndings = {'їх', 'ньої', 'нього', 'ній', 'ні', 'на', 'не', 'ну', 'ий'};

// Irregular forms and diminutives: form -> base. Keys and values are folded below.
const _rawAliases = {
  'солі': 'сіль', 'сіллю': 'сіль', 'сіллі': 'сіль',
  'яєць': 'яйця', 'яйце': 'яйця', 'яйцо': 'яйця', 'яйцем': 'яйця',
  'перцю': 'перець', 'перця': 'перець', 'перцем': 'перець',
  'цукру': 'цукор', 'цукром': 'цукор',
  'оцту': 'оцет', 'оцтом': 'оцет',
  'кропу': 'кріп', 'кропом': 'кріп',
  'цибулина': 'цибуля', 'цибулини': 'цибуля', 'цибулин': 'цибуля', 'цибулину': 'цибуля',
  'морквина': 'морква', 'морквини': 'морква', 'морквин': 'морква', 'морквину': 'морква',
  'картоплина': 'картопля', 'картоплини': 'картопля', 'картоплин': 'картопля', 'картоплину': 'картопля',
  'помідорів': 'помідори',
  'огірка': 'огірок', 'огірків': 'огірок', 'огірки': 'огірок',
  'кабачка': 'кабачок', 'кабачки': 'кабачок', 'кабачків': 'кабачок',
  'горошку': 'горошок',
  'булочок': 'булочка', 'булочки': 'булочка',
  'оселедця': 'оселедець',
  'родзинок': 'родзинки',
  'печериць': 'печериці',
  'сосисок': 'сосиски',
  'ягід': 'ягоди',
  'вершків': 'вершки',
  'яблук': 'яблука', 'яблуко': 'яблука',
  'крохмалю': 'крохмаль',
  'моркви': 'морква',
  'гречки': 'гречка',
  'буряків': 'буряк',
  'бурячок': 'буряк', 'бурячка': 'буряк',
  'тунця': 'тунець', 'тунцю': 'тунець',
  'перці': 'перець', 'перців': 'перець',
  'паличок': 'палички', 'палички': 'палички',
  'гомілок': 'гомілки',
  'яиц': 'яйцо',
  'яєчка': 'яйця',
  'огурца': 'огурец', 'огурцов': 'огурец',
  'тунца': 'тунець',
  'луковица': 'лук', 'луковицы': 'лук', 'луковиц': 'лук',
  'соку': 'сік',
  'креветок': 'креветки',
  'фісташок': 'фісташки',
  'вишень': 'вишні',
  'оливок': 'оливки',
  'кешью': "кеш'ю",
};

final _aliases = {for (final e in _rawAliases.entries) _fold(e.key): _fold(e.value)};

// Words that describe the state of a product in the text and never name it ("сирої картоплі").
const _rawWords = {'сирий', 'сира', 'сирої', 'сирого', 'сирих', 'сирі', 'сырой', 'сырая', 'сырые', 'сырого'};

// Neutral words: they do not name a product and do not need a catalog word to be accounted for.
const _neutralStems = [
  'свіж', 'молод', 'велик', 'невелик', 'середн', 'дрібн', 'крупн', 'червон', 'біл', 'жовт', 'ріпчаст',
  'очищен', 'нарізан', 'подрібнен', 'натерт', 'мелен', 'молот', 'відварен', 'варен', 'охолоджен', 'якісн',
  'домашн', 'стигл', 'спіл', 'солодк', 'цілий', 'ціл', 'тонк', 'холодн', 'тепл', 'гаряч', 'розтоплен',
  'морськ', 'жирн', 'свеж', 'средн', 'мелк', 'красн', 'бел', 'желт',
];

const _neutralWords = {
  'зубчик', 'зубчики', 'зубчиків', 'зубчика', 'зубець', 'зубці', 'зубців', 'зубок', 'зубки', 'пучок', 'пучка', 'пучки',
  'головка', 'головки', 'головок', 'стебло', 'стебла', 'гілочка', 'гілочки', 'гілочок',
  'зерно', 'зерна', 'зерен', 'зернах', 'шматок', 'шматки', 'шт', 'штук', 'штуки', 'банка', 'банки',
  'розміру', 'жирності', 'для', 'смаження', 'подачі', 'посипання', 'змащування', 'прикраси', 'тіста',
  'за', 'по', 'смаком', 'смаку', 'бажанням', 'в', 'у', 'із', 'з', 'до', 'приблизно', 'трохи', 'листя',
  'листок', 'листочків', 'щіпка', 'дрібка', 'та',
  'дрібки', 'щіпки', 'щепот', 'щепотка', 'щепотки', 'жменя', 'жмені', 'кілька', 'скибка', 'скибки', 'скибочки',
  'шматочок', 'шматочки', 'упаковка', 'упаковки', 'пачка', 'пачки', 'пляшка', 'крапля', 'краплі', 'листки',
  'листочки', 'гілка', 'вкусу', 'жарки', 'подачи', 'желанию',
};

// Words that are a per-product description ("грецького йогурту"); only for that product id.
const _extraStems = <String, List<String>>{
  'milk': ['коров'],
  'flour': ['пшеничн', 'вищ', 'гатунк', 'сорт'],
  'rice': ['кругл', 'круглозерн', 'довгозерн', 'пропарен', 'басмат'],
  'salt': ['кам', 'кухонн'],
  'sunflower_oil': ['рослинн', 'рафінован'],
  'yeast': ['сух'],
  'cocoa': ['порошк'],
  'egg': ['куряч', 'куриное', 'куриные', 'куриных'],
  'black_pepper': ['свіжозмелен'],
  'yogurt': ['грецьк'],
};

// Other names of a catalog product ("помідори черрі" is tomato). Each phrase is matched like a catalog name,
// and only for an id that is in the catalog given to matchCatalog.
const _synonyms = <String, List<String>>{
  'tomato': ['помідори черрі', 'черрі', 'томати', 'томати черрі', 'помидоры', 'помидор'],
  'cucumber': ['огірочки', 'огурец', 'огурцы'],
  'bell_pepper': ['перець солодкий', 'перець червоний солодкий', 'перец болгарский', 'перец сладкий'],
  'paprika': ['перець солодкий мелений'],
  'onion': ['лук', 'лук репчатый', 'цибулька'],
  'spring_onion': ['зелений лук', 'зеленый лук'],
  'garlic': ['чеснок'],
  'potato': ['картофель', 'картошка'],
  'carrot': ['морковь', 'морковка'],
  'beet': ['свекла'],
  'dill': ['укроп'],
  'mushrooms': ['шампіньйони', 'шампиньоны'],
  'zucchini': ['цукіні'],
  'butter': ['масло сливочное'],
  'sunflower_oil': ['масло растительное', 'масло подсолнечное', 'масло соняшникове'],
  'flour': ['мука', 'мука пшеничная'],
  'sugar': ['сахар'],
  'salt': ['соль'],
  'black_pepper': ['перець черный молотый'],
  'pasta': ['паста', 'спагеті', 'спагетти', 'пенне', 'фузілі', 'вермішель', 'макаронні вироби'],
  'oats': ['вівсянка', "вівсяні хлоп'я", 'овсяные хлопья'],
  'buckwheat': ['крупа гречана'],
  'semolina': ['крупа манна'],
  'millet': ['крупа пшоняна'],
  'chicken_breast': ['куряча грудка', 'куриное филе', 'куриная грудка', 'куряча грудинка'],
  'chicken_drumsticks': ['курячі ніжки', 'гомілки'],
  'minced_meat': ['фарш'],
  'beef': ['говядина'],
  'mustard': ['горчица'],
  'soy_sauce': ['соевый соус'],
  'tomato_paste': ['томатная паста'],
  'cottage_cheese': ['творог'],
  'cheese': ['сир твердий', 'твердый сыр', 'сыр'],
  'feta': ['сир фета'],
  'mozzarella': ['сир моцарела'],
  'brynza': ['сир бринза'],
  'processed_cheese': ['плавлений сирок'],
  'walnuts': ['грецькі горіхи', 'грецкие орехи'],
  'raisins': ['изюм'],
  'cinnamon': ['корица'],
  'vinegar': ['уксус'],
  'bread': ['хлеб'],
  'bay_leaf': ['лавровый лист'],
  'tuna': ['тунец', 'тунец консервированный'],
  'egg': ['яйца', 'яйцо'],
};

// A generic head word alone does not name a product ("крупи" is not "Крупа перлова").
const _genericHeads = {'філе', 'крупа', 'листи', 'локшина'};

final _digitsOnly = RegExp(r'^\d+$');

List<String> _words(String s) => _fold(_normalize(s)).split(' ').where((w) => w.isNotEmpty).toList();

bool _ignoredWord(String w) => w.length < 2 || _digitsOnly.hasMatch(w) || w == 'го';

bool _isRaw(String w) => _rawWords.contains(w);

bool _endsWithInflection(String rest) => _endings.contains(rest) || _extraEndings.contains(rest);

bool _startsWithStem(String w, String stem) => w.startsWith(stem) && _endsWithInflection(w.substring(stem.length));

bool _isNeutral(String w) => _neutralWords.contains(w) || _neutralStems.any((s) => _startsWithStem(w, s));

/// Whether two words are forms of the same word ("борошна" and "борошно", "цибулі" and "цибуля").
/// Same base through [_aliases], or a common beginning of 3+ letters where both endings are inflection endings.
bool _sameWord(String a, String b) {
  a = _aliases[a] ?? a;
  b = _aliases[b] ?? b;
  if (a == b) return true;
  final shortest = a.length < b.length ? a.length : b.length;
  var common = 0;
  while (common < shortest && a.codeUnitAt(common) == b.codeUnitAt(common)) {
    common++;
  }
  for (var k = common; k >= 3; k--) {
    if (_endings.contains(a.substring(k)) && _endings.contains(b.substring(k))) return true;
  }
  return false;
}

/// Whether the written word [w] is a form of the catalog name word [nameWord] (raw words never are).
bool _matchesName(String nameWord, String w) => !_isRaw(w) && _sameWord(nameWord, w);

/// Whether the written word [w] is explained: a name word, a neutral word or a per-product description.
bool _accountedFor(String w, List<String> nameWords, String id) {
  if (_isRaw(w) || _isNeutral(w)) return true;
  if (nameWords.any((nw) => _matchesName(nw, w))) return true;
  return (_extraStems[id] ?? const <String>[]).any((s) => _startsWithStem(w, s));
}

/// The catalog id whose name is the best fit for [written] (a product as typed in a recipe), or null.
/// The first word of the catalog name must be found in [written] ("капусти" is "Капуста білокачанна").
/// Every word of [written] must be explained by the name (or be neutral or a per-product description):
/// a wrong product is worse than none, so "Згущене молоко" is not milk. Each name word found adds to
/// the score and each one missing takes a little off, so "цибулі" is "Цибуля" and not "Цибуля зелена",
/// and "зеленої цибулі" is the other way round. A tie goes to the entry whose first name word is a form of
/// the first written word (neutral words skipped: "куряче філе" is "Куряче філе", not "Філе курячого стегна"),
/// then to the shorter name.
/// With [wholeName], a name or synonym phrase is taken only when all of its words are found in [written].
String? matchCatalog(
  String written,
  Map<String, String> catalog, {
  Map<String, List<String>> synonyms = _synonyms,
  bool wholeName = false,
}) {
  final words = _words(written).where((w) => !_ignoredWord(w)).toList();
  if (words.isEmpty) return null;
  String? firstWritten;
  for (final w in words) {
    if (!_isNeutral(w)) {
      firstWritten = w;
      break;
    }
  }
  String? best;
  var bestScore = -1 << 30;
  var bestLength = 1 << 30;
  var bestFirst = false;
  // Each catalog name, then the synonym phrases of its id: all of them are scored the same way.
  final candidates = <(String, String)>[
    for (final entry in catalog.entries) ...[
      (entry.key, entry.value),
      for (final phrase in synonyms[entry.key] ?? const <String>[]) (entry.key, phrase),
    ],
  ];
  for (final (id, name) in candidates) {
    final nameWords = _words(name);
    if (nameWords.isEmpty) continue;
    if (!words.any((w) => _matchesName(nameWords.first, w))) continue;
    if (!words.every((w) => _accountedFor(w, nameWords, id))) continue;
    final matchedNames = [
      for (final nw in nameWords)
        if (words.any((w) => _matchesName(nw, w))) nw,
    ];
    final matched = matchedNames.length;
    if (wholeName && matched != nameWords.length) continue;
    if (matched == 1 && nameWords.length > 1 && _genericHeads.contains(matchedNames.first)) continue;
    final score = matched * 10 - (nameWords.length - matched);
    final first = firstWritten != null && _matchesName(nameWords.first, firstWritten);
    final bool better;
    if (score != bestScore) {
      better = score > bestScore;
    } else if (first != bestFirst) {
      better = first;
    } else {
      better = name.length < bestLength;
    }
    if (better) {
      best = id;
      bestScore = score;
      bestLength = name.length;
      bestFirst = first;
    }
  }
  return best;
}

const _waterWords = {
  'вода', 'води', 'воду', 'водою', 'воді', 'окріп', 'окропу', 'окропом', "кип'яток", "кип'ятку", "кип'ятком",
  'кипяток', 'кипятка', 'воды', 'water',
};

const _waterQualifiers = {
  'холодна', 'холодної', 'гаряча', 'гарячої', 'тепла', 'теплої', "кип'ячена", "кип'яченої", 'переварена',
  'перевареної', 'фільтрована', 'фільтрованої', 'питна', 'питної', 'крижана', 'крижаної', 'горячей',
  'холодной', 'теплой', 'cold', 'hot', 'warm', 'boiling',
};

/// Whether a product name is water ("Вода", "Холодна вода", "кип'яток"). Water is never an ingredient:
/// it is written in the step text. "Кокосова вода" and "вода з-під огірків" are not water.
bool isWater(String name) {
  final words = _normalize(name).split(' ').where((w) => w.isNotEmpty).toList();
  var hasWaterWord = false;
  for (final w in words) {
    if (_waterWords.contains(w)) {
      hasWaterWord = true;
    } else if (!_waterQualifiers.contains(w)) {
      return false;
    }
  }
  return hasWaterWord;
}

const _unitNames = {'g': 'г', 'ml': 'мл', 'tsp': 'ч. л.', 'tbsp': 'ст. л.', 'pcs': 'шт'};

/// The water amount as the text writes it: "2000 мл", "1 ст. л.", "1,5 шт" (integers without ".0", a decimal comma).
String waterAmountText(double amount, String unit) {
  final number = amount == amount.roundToDouble()
      ? amount.round().toString()
      : amount.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '').replaceAll('.', ',');
  return '$number ${_unitNames[unit] ?? 'шт'}';
}

/// Puts the water of the ingredient section ([amounts], as "2000 мл") into the first step: "Вода: 2000 мл."
/// When the steps are full, the text goes to [skipped] instead, so the water is not lost.
List<String> withWaterStep(List<String> steps, List<String> amounts, List<String> skipped) {
  if (amounts.isEmpty) return steps;
  final text = 'Вода: ${amounts.join(', ')}.';
  if (steps.length < maxSteps) return [text, ...steps];
  skipped.add(text);
  return steps;
}

/// "1. Змішайте" or "- Змішайте" becomes "Змішайте".
String _stripStepMarker(String line) => line.replaceFirst(RegExp(r'^(?:\d+[.)]|[-•*–—])\s*'), '').trim();

/// Cooking verbs in the imperative, as recipe steps write them.
const _imperatives = {
  'змішайте', 'перемішайте', 'вимішайте', 'замішайте', 'розмішайте', 'наріжте', 'поріжте', 'розріжте', 'надріжте',
  'обріжте', 'поставте', 'відставте', 'залиште', 'відваріть', 'зваріть', 'варіть', 'проваріть', 'доваріть',
  'додайте', 'покладіть', 'викладіть', 'кладіть', 'перекладіть', 'складіть', 'влийте', 'залийте', 'налийте',
  'злийте', 'полийте', 'підсмажте', 'обсмажте', 'смажте', 'посмажте', 'запечіть', 'запікайте', 'випікайте', 'печіть',
  'тушкуйте', 'протушкуйте', 'потушкуйте', 'збийте', 'збивайте', 'натріть', 'почистіть', 'очистіть', 'помийте',
  'промийте', 'вимийте', 'посоліть', 'поперчіть', 'приправте', 'подавайте', 'подайте', 'накрийте', 'посипте',
  'посипайте', 'змастіть', 'розігрійте', 'нагрійте', 'доведіть', 'зніміть', 'візьміть', 'розтопіть', 'розведіть',
  'всипте', 'насипте', 'висипте', 'замочіть', 'охолодіть', 'остудіть', 'сформуйте', 'розкачайте', 'замісіть',
  'вимісіть', 'подрібніть', 'розімніть', 'пасеруйте', 'спасеруйте', 'процідіть', 'відкиньте', 'киньте', 'вбийте',
  'збризніть', 'прикрасьте', "з'єднайте", 'наповніть', 'розподіліть', 'увімкніть', 'готуйте', 'приготуйте',
  'перенесіть', 'дістаньте', 'вийміть', 'зачекайте', 'посічіть', 'покришіть', 'відбийте', 'замаринуйте', 'маринуйте',
};

/// "1." or "2)" of a step; in front of another number it is a mark of an ingredient list.
final _stepNumber = RegExp(r'^\d+[.)](?!\s*(?:\d|½))');

/// The numbering starts over after the ingredients: the first step, however short ("1. Змішати.").
final _firstStep = RegExp(r'^1[.)](?!\s*(?:\d|½))');

/// Abbreviations of units: their dots do not end a sentence.
final _unitAbbreviation = RegExp(r'(?<![\p{L}])(?:ст|ч)\s*\.\s*л\s*\.?|(?<![\p{L}])(?:гр|г|мл|л|кг|шт)\.(?=\s+\p{Ll})', unicode: true);

bool _looksLikeStep(String line) {
  if (_stepNumber.hasMatch(line)) return true;
  final text = line.replaceAll(_unitAbbreviation, ' ');
  if (RegExp(r'[.!?]$|\. ').hasMatch(text)) return true;
  return _hasImperative(line);
}

/// A step by its words only: a step number or an imperative verb. Punctuation does not count here,
/// so an ingredient line that ends with a period is still an ingredient.
bool _isStepByWords(String line) => _stepNumber.hasMatch(line) || _hasImperative(line);

bool _hasImperative(String line) => _normalize(line).split(' ').any(_imperatives.contains);

/// Whether an ingredient line comes at [from] or later, before a header of the steps.
bool _ingredientFollows(List<String> lines, int from) {
  for (final line in lines.skip(from)) {
    if (_stepsHeader.hasMatch(line)) return false;
    if (parseIngredientLine(line) != null && !_isStepByWords(line)) return true;
  }
  return false;
}

final _onlyLink = RegExp(r'^https?://\S+$', caseSensitive: false);

/// Reads a recipe pasted as text. [catalog] maps catalog ids to their names. Never throws; text with
/// nothing recognisable gives an empty result. Limits of an own recipe ([maxLines], [maxSteps],
/// [maxStepLength]) are respected: ingredients over the limit go to skipped, extra steps are dropped.
ImportedRecipe parseRecipeText(String text, Map<String, String> catalog) {
  String? title;
  final lines = <ImportedLine>[];
  final steps = <String>[];
  final skipped = <String>[];
  // Amounts of water from the ingredient section; they go into a step, not into the lines.
  final waterAmounts = <String>[];
  // none: before any header; ingredients and steps: after a header, or once a step was recognised.
  var section = 'none';

  // Empty lines and lines that are only a link say nothing about the recipe.
  final source = [
    for (final raw in text.split(RegExp(r'\r?\n')))
      if (raw.trim() case final line when line.isNotEmpty && !_onlyLink.hasMatch(line)) line,
  ];
  for (final (i, line) in source.indexed) {
    if (_ingredientsHeader.hasMatch(line)) {
      section = 'ingredients';
      continue;
    }
    if (_stepsHeader.hasMatch(line)) {
      section = 'steps';
      continue;
    }

    if (section == 'steps') {
      final step = _stripStepMarker(line);
      if (step.isNotEmpty && steps.length < maxSteps) steps.add(_cut(step, maxStepLength));
      continue;
    }

    final parsed = parseIngredientLine(line);
    if (parsed != null) {
      if (section == 'none') section = 'ingredients';
      if (isWater(parsed.name)) {
        waterAmounts.add(waterAmountText(parsed.amount, parsed.unit));
        continue;
      }
      if (lines.length < maxLines) {
        lines.add(ImportedLine(
          name: parsed.name,
          amount: parsed.amount,
          unit: _unitOf(parsed.unit),
          ingredientId: matchCatalog(parsed.name, catalog),
        ));
      } else {
        skipped.add(line);
      }
      continue;
    }

    // The first short line before anything else is the title.
    if (section == 'none' && title == null && line.length <= _maxTitle) {
      title = line.replaceFirst(RegExp(r'^#+\s*'), '');
      continue;
    }

    // A line that reads like a step, with no ingredients after it, is where the steps begin.
    // A short one needs more proof: a cooking verb or a "1." after the ingredients.
    // Any other line that is not an ingredient is reported as skipped.
    final startsSteps = line.length > 30
        ? _looksLikeStep(line)
        : _hasImperative(line) || (lines.isNotEmpty && _firstStep.hasMatch(line));
    if (startsSteps && !_ingredientFollows(source, i + 1)) {
      section = 'steps';
      if (steps.length < maxSteps) steps.add(_cut(_stripStepMarker(line), maxStepLength));
    } else {
      skipped.add(_stripStepMarker(line));
    }
  }

  return ImportedRecipe(
    title: title,
    lines: lines,
    steps: withWaterStep(steps, waterAmounts, skipped),
    skipped: capSkipped(skipped),
  );
}

String _cut(String s, int max) => s.length <= max ? s : s.substring(0, max);
