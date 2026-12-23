/// A time found in the text of a cooking step, offered as a timer.
class StepTimer {
  const StepTimer(this.seconds);

  final int seconds;

  /// "5 хв", "30 с", "1 год", "1 год 30 хв".
  String get label {
    if (seconds < 60) return '$seconds с';
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;
    return [
      if (hours > 0) '$hours год',
      if (minutes > 0) '$minutes хв',
      if (hours == 0 && secs > 0) '$secs с',
    ].join(' ');
  }

  @override
  bool operator ==(Object other) => other is StepTimer && other.seconds == seconds;

  @override
  int get hashCode => seconds.hashCode;

  @override
  String toString() => 'StepTimer($label)';
}

const _letters = 'а-яіїєґА-ЯІЇЄҐ';

// An amount followed by a time unit. The amount is a number with a decimal comma or point
// ("1,5", "1.5"), a range of such numbers ("7-10", "1,5–2"), or "пів" (half). The short forms
// must not be the start of a longer word ("2 год" yes, "2 годувати" no), and "пів" must not be
// the end of a longer word.
final _time = RegExp(
  '((?:\\d+(?:[.,]\\d+)?(?:\\s*[–\\-]\\s*\\d+(?:[.,]\\d+)?)?)|(?<![$_letters])пів)'
  '\\s*'
  '(хвилин(?:а|и|у|і|ою|ах|ку|ці)?(?![$_letters])'
  '|секунд(?:а|и|у|і|ою|ах)?(?![$_letters])'
  '|годин(?:а|и|у|і|ою|ах)?(?![$_letters])'
  '|хв\\.?(?![$_letters])|сек\\.?(?![$_letters])|год\\.?(?![$_letters]))',
);

final _firstNumber = RegExp(r'\d+(?:[.,]\d+)?');

/// The times in one step, in the order they appear, without repeats, at most [limit].
///
/// Rules:
/// - An amount is a whole number ("5"), a decimal with a comma or a point ("1,5", "1.5"),
///   or "пів" (half: "пів години" = 0.5 hours).
/// - A range ("7–10 хвилин", "1,5-2 години") gives its lower end, so the dish is checked on time.
/// - Seconds = amount * unit length, rounded. Units: секунда, хвилина (хв), година (год).
/// - Times shorter than a second or longer than 12 hours are skipped.
List<StepTimer> timersIn(String step, {int limit = 3}) {
  final found = <StepTimer>[];
  for (final m in _time.allMatches(step.toLowerCase())) {
    final amountText = m.group(1)!;
    final value = amountText.startsWith('пів')
        ? 0.5
        : double.parse(_firstNumber.firstMatch(amountText)!.group(0)!.replaceAll(',', '.'));
    final unit = m.group(2)!;
    final unitSeconds = unit.startsWith('хв')
        ? 60
        : unit.startsWith('сек')
            ? 1
            : 3600;
    final seconds = (value * unitSeconds).round();
    // Nothing shorter than a second, nothing longer than half a day.
    if (seconds < 1 || seconds > 12 * 3600) continue;
    final timer = StepTimer(seconds);
    if (!found.contains(timer)) found.add(timer);
    if (found.length == limit) break;
  }
  return found;
}
