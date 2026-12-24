import 'cooking_verbs.dart';

/// One ingredient line found in pasted text.
class ParsedLine {
  const ParsedLine({required this.name, required this.amount, required this.unit});

  /// The product as written ("борошна", "Молоко"), trimmed.
  final String name;

  /// In the base unit [unit] (kilograms are grams, litres are millilitres).
  final double amount;

  /// One of 'g', 'ml', 'tsp', 'tbsp', 'pcs'.
  final String unit;

  @override
  String toString() => 'ParsedLine($name, $amount $unit)';
}

const _maxAmount = 1000000;
const _maxName = 80;

// Unit words, longest forms first inside a group. Each maps to (base unit, factor).
// "ст. л." and "ч. л." may be written with or without dots and spaces.
final _units = <(RegExp, String, double)>[
  (RegExp(r'^(?:столов\p{L}*\s+ложк\p{L}*|ст\s*\.?\s*л\s*\.?)(?![\p{L}])', unicode: true), 'tbsp', 1),
  (RegExp(r'^(?:чайн\p{L}*\s+ложк\p{L}*|ч\s*\.?\s*л\s*\.?)(?![\p{L}])', unicode: true), 'tsp', 1),
  (RegExp(r'^(?:кілограм\p{L}*|кг)(?![\p{L}])', unicode: true), 'g', 1000),
  (RegExp(r'^(?:грам\p{L}*|гр|г)\.?(?![\p{L}])', unicode: true), 'g', 1),
  (RegExp(r'^(?:мілілітр\p{L}*|мл)\.?(?![\p{L}])', unicode: true), 'ml', 1),
  (RegExp(r'^(?:літр\p{L}*|л)\.?(?![\p{L}])', unicode: true), 'ml', 1000),
  (RegExp(r'^склян\p{L}*(?![\p{L}])', unicode: true), 'ml', 250),
  (RegExp(r'^стакан\p{L}*(?![\p{L}])', unicode: true), 'ml', 250),
  (RegExp(r'^(?:штук\p{L}*|шт)\.?(?![\p{L}])', unicode: true), 'pcs', 1),
  // Cans: "1 банка кукурудзи", "1 бан. тунця", "2 б. горошку" are one piece each.
  (RegExp(r'^(?:банк\p{L}*|бан|б(?=\.))\.?(?![\p{L}])', unicode: true), 'pcs', 1),
];

// A number: "1 1/2", "1/2", "0,5", "0.5", "200", "½".
final _number = RegExp(r'^(?:(\d+)\s+(\d+)\s*/\s*(\d+)|(\d+)\s*/\s*(\d+)|(\d+(?:[.,]\d+)?)|(½))');

double? _valueOf(RegExpMatch m) {
  if (m.group(1) != null) {
    final den = int.parse(m.group(3)!);
    return den == 0 ? null : int.parse(m.group(1)!) + int.parse(m.group(2)!) / den;
  }
  if (m.group(4) != null) {
    final den = int.parse(m.group(5)!);
    return den == 0 ? null : int.parse(m.group(4)!) / den;
  }
  if (m.group(6) != null) return double.parse(m.group(6)!.replaceAll(',', '.'));
  return 0.5;
}

/// A number at the start of [text] and the text after it.
/// A range "200-300" or "200 – 300" takes the upper end, so that enough is bought:
/// the value is the larger of the two numbers and the rest starts after the second one.
(double, String)? _numberAtStart(String text) {
  final m = _number.firstMatch(text);
  if (m == null) return null;
  final value = _valueOf(m);
  if (value == null) return null;
  final rest = text.substring(m.end);
  final dash = RegExp(r'^\s*[-–—]\s*').firstMatch(rest);
  if (dash != null) {
    final upper = _number.firstMatch(rest.substring(dash.end));
    if (upper != null) {
      final upperValue = _valueOf(upper);
      if (upperValue == null) return null;
      final larger = value > upperValue ? value : upperValue;
      return (larger, rest.substring(dash.end + upper.end));
    }
  }
  return (value, rest);
}

/// A unit word at the start of [text]: (base unit, factor, rest).
(String, double, String)? _unitAtStart(String text) {
  for (final (re, unit, factor) in _units) {
    final m = re.firstMatch(text);
    if (m != null) return (unit, factor, text.substring(m.end));
  }
  return null;
}

String _cleanName(String raw) {
  var name = raw.replaceAll(RegExp(r'\([^)]*\)'), ' ');
  // A comma cuts the name, except a decimal comma between two digits ("Молоко 2,5%").
  final comma = RegExp(r'(?<!\d),|,(?!\d)').firstMatch(name);
  if (comma != null) name = name.substring(0, comma.start);
  return name.replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'^[\s\-–—:.]+|[\s\-–—:.]+$'), '').trim();
}

/// A measure word ("зубчик", "банка", "щіпка") that turns a count into grams.
class _Measure {
  _Measure(this.word, this.accepts, this.grams, {this.weighable = false, this.suffix = ''});

  /// Matches the word at the start of the text after the count.
  final RegExp word;

  /// True when the cleaned product name is one this word applies to.
  final bool Function(String product) accepts;

  /// Grams per one unit of the word.
  final double grams;

  /// Banki and packs: an explicit "(240 г)" in the text wins over [grams].
  final bool weighable;

  /// Appended to the product name, unless the product already says it ("консерв").
  final String suffix;
}

RegExp _re(String src) => RegExp(src, unicode: true, caseSensitive: false);

/// The word, with an optional size adjective in front and an optional dot after.
RegExp _word(String src) => _re(
    r'^(?:(?:вели|невели|мален|середн|больш|крупн)\p{L}*\s+)?(?:' + src + r')\.?(?![\p{L}])');

bool Function(String) _has(String src) {
  final re = _re(src);
  return (p) => re.hasMatch(p);
}

bool Function(String) _hasNot(String src, String not) {
  final re = _re(src);
  final bad = _re(not);
  return (p) => re.hasMatch(p) && !bad.hasMatch(p);
}

bool _any(String product) => product.isNotEmpty;

final _measures = <_Measure>[
  _Measure(_word(r'зубчик|зубчики|зубчиків|зубчика|зубчиков|зубок|зубки|зубці|зубців|зуб'),
      _has(r'часник|чеснок'), 5),
  _Measure(_word(r'головка|головки|головок|голівка|голівки|голівок'), _has(r'часник|чеснок'), 40),
  _Measure(
      _word(r'пучок|пучки|пучків|пучка|пучков'),
      _has(r'кріп|кроп|укроп|петрушк|зелен\p{L}*\s+(?:цибул|лук)|(?:цибул|лук)\p{L}*\s+зелен|базилік|базилик'),
      40),
  _Measure(_word(r'банк\p{L}*|бан\.|б\.'), _hasNot(r'квасол|фасол', r'стручк'), 400, weighable: true),
  _Measure(_word(r'банк\p{L}*|бан\.|б\.'), _hasNot(r'кукурудз|кукуруз', r'крохмал|борошн|круп|олі|мук|масл'), 340,
      weighable: true),
  _Measure(_word(r'банк\p{L}*|бан\.|б\.'), _hasNot(r'горош', r'замор|морож'), 400,
      weighable: true, suffix: ' консервованого'),
  _Measure(_word(r'банк\p{L}*|бан\.|б\.'), _has(r'тун(?:е|ц)'), 160, weighable: true),
  _Measure(_word(r'банк\p{L}*|бан\.|б\.'), _has(r'(?<!\p{L})нут(?:у)?(?![\p{L}])'), 400, weighable: true),
  _Measure(_word(r'банк\p{L}*|бан\.|б\.'), _has(r'згущ'), 370, weighable: true),
  _Measure(_word(r'банк\p{L}*|бан\.|б\.'), _has(r'кокосов\p{L}*\s+молок'), 400, weighable: true),
  _Measure(
      _word(r'пачка|пачки|пачок|пач|упаковка|упаковки|упаковок|уп'),
      _has(r'^(?:вершков\p{L}*\s+|сливочн\p{L}*\s+)?(?:масло|масла)(?:\s+(?:вершков|сливочн)\p{L}*)?$'),
      200,
      weighable: true),
  _Measure(_word(r'пачка|пачки|пачок|пач|упаковка|упаковки|упаковок|уп'),
      _has(r'кисломолочн|творог'), 350, weighable: true),
  _Measure(_word(r'пачка|пачки|пачок|пач|упаковка|упаковки|упаковок|уп'),
      _has(r'макарон|спагет'), 400, weighable: true),
  _Measure(_word(r'пачка|пачки|пачок|пач|упаковка|упаковки|упаковок|уп'),
      _has(r'^рис(?:у|а)?$'), 800, weighable: true),
  _Measure(_word(r'пачка|пачки|пачок|пач|упаковка|упаковки|упаковок|уп'), _has(r'гречк'), 800,
      weighable: true),
  _Measure(_word(r'пачка|пачки|пачок|пач|упаковка|упаковки|упаковок|уп'), _has(r'дріжд|дрожж'), 11,
      weighable: true),
  _Measure(_word(r'пачка|пачки|пачок|пач|упаковка|упаковки|упаковок|уп'),
      _has(r'розпушувач|разрыхлител'), 12, weighable: true),
  _Measure(_word(r'плитка|плитки|плиток|плитку'), _has(r'шокол'), 100, weighable: true),
  _Measure(_word(r'щіпка|щіпки|щіпок|щепот|щепотка|щепотки|дрібка|дрібки'), _any, 1),
  _Measure(_word(r'скибка|скибки|скибок|скибочка|скибочки|ломтик(?:и|ів|ов|а)'),
      _hasNot(r'хліб|хлеб', r'тост'), 30),
  _Measure(_word(r'стебло|стебла|стеблів|стебель'), _has(r'селер|сельдер'), 40),
];

final _gramsInText = _re(r'\(?\s*(\d+)\s*(?:г|гр)(?![\p{L}])\.?\s*\)?');
final _onlyDots = RegExp(r'^[\s.]*$');

/// One measure word with its product: grams for the whole count, or null when the table does not match.
ParsedLine? _measuredLine(_Measure m, String productRaw, double count) {
  final w = m.weighable ? _gramsInText.firstMatch(productRaw) : null;
  final grams = w == null ? m.grams : double.parse(w.group(1)!);
  final product = _cleanName(w == null ? productRaw : productRaw.replaceFirst(w.group(0)!, ' '));
  if (product.isEmpty || !m.accepts(product)) return null;
  final named = m.suffix.isNotEmpty && !_re(r'консерв').hasMatch(product) ? '$product${m.suffix}' : product;
  return _build(named, count * grams, 'g');
}

/// Amount first: "2 зубчики часнику", "1 банка (240 г) квасолі". The product is what follows the word.
ParsedLine? _measureAmountFirst(String rest, double count) {
  final text = rest.trimLeft();
  for (final m in _measures) {
    final hit = m.word.firstMatch(text);
    if (hit == null) continue;
    final res = _measuredLine(m, text.substring(hit.end), count);
    if (res != null) return res;
  }
  return null;
}

/// Name first: "Часник 3 зубчики", "Соль 2 щепот.". Only dots and spaces may follow the word.
ParsedLine? _measureNameFirst(String name, String rest, double count) {
  final text = rest.trimLeft();
  for (final m in _measures) {
    final hit = m.word.firstMatch(text);
    if (hit == null || !_onlyDots.hasMatch(text.substring(hit.end))) continue;
    final res = _measuredLine(m, name, count);
    if (res != null) return res;
  }
  return null;
}

ParsedLine? _build(String name, double amount, String unit) {
  final clean = _cleanName(name);
  if (clean.isEmpty || clean.length > _maxName) return null;
  if (amount <= 0 || amount > _maxAmount) return null;
  return ParsedLine(name: clean, amount: amount, unit: unit);
}

/// Reads one line like "200 г борошна", "2 ст. л. олії", "1/2 лимона", "Молоко: 250 мл".
/// Returns null when the line is not an ingredient. Never throws.
ParsedLine? parseIngredientLine(String line) {
  try {
    var text = line.replaceAll(RegExp(r'\s+'), ' ').trim();
    // List markers: bullets and dashes, and "1." or "2)" of a numbered list.
    // A bare "-5 г" is a negative number, not a bullet: a dash is a marker only before a space.
    if (RegExp(r'^[-–—]\d').hasMatch(text)) return null;
    text = text.replaceFirst(RegExp(r'^[-•*–—]\s*'), '');
    final name = text.replaceFirst(RegExp(r'^\d+[.)]\s+'), '');
    // "2. Смажте по 2 хвилини" and "1. Додати олію 2 ст. л." are numbered steps, not ingredients.
    if (name != text && !RegExp(r'^[\d½]').hasMatch(name) && hasCookingVerb(name)) return null;
    text = name;
    if (text.isEmpty) return null;

    // 1. Amount first: "200 г борошна", "3 яйця".
    final first = _numberAtStart(text);
    if (first != null) {
      var rest = first.$2.trimLeft();
      final measured = _measureAmountFirst(rest, first.$1);
      if (measured != null) return measured;
      final unit = _unitAtStart(rest);
      if (unit != null) return _build(unit.$3, first.$1 * unit.$2, unit.$1);
      return _build(rest, first.$1, 'pcs');
    }

    // 2. Name first, amount after a separator: "Борошно - 200 г", "Цукор 2 ст. л.".
    // The amount digit is not the start of a percentage: "Сметана 20% 100 г" is name "Сметана 20%".
    final m = RegExp(r'^(.*?)[\s:–—-]+((?:\d(?![\d.,]*\s*%)|½).*)$').firstMatch(text);
    if (m == null) return null;
    final tail = _numberAtStart(m.group(2)!);
    if (tail == null) return null;
    final measured = _measureNameFirst(m.group(1)!, tail.$2, tail.$1);
    if (measured != null) return measured;
    final unit = _unitAtStart(tail.$2.trimLeft());
    if (unit != null && unit.$3.trim().isNotEmpty) return null;
    if (unit != null) return _build(m.group(1)!, tail.$1 * unit.$2, unit.$1);
    if (tail.$2.trim().isNotEmpty) return null;
    return _build(m.group(1)!, tail.$1, 'pcs');
  } on Object {
    return null;
  }
}
