/// How long a cooked dish keeps, for dishes that are made ahead ("prep").
/// Cooked food in the fridge: 3-4 days is the usual food-safety advice;
/// the freezer is about quality, so it is given in whole months.
class Storage {
  const Storage({required this.fridgeDays, this.freezerDays});

  final int fridgeDays;

  /// Null when the dish does not freeze well.
  final int? freezerDays;
}

/// "1 день", "3 дні", "5 днів" (Ukrainian plural forms).
String daysText(int n) {
  final last = n % 10;
  final lastTwo = n % 100;
  if (lastTwo >= 11 && lastTwo <= 14) return '$n днів';
  if (last == 1) return '$n день';
  if (last >= 2 && last <= 4) return '$n дні';
  return '$n днів';
}

/// After "до": "до 1 дня", "до 3 днів", "до 21 дня".
String upToDaysText(int n) => (n % 10 == 1 && n % 100 != 11) ? '$n дня' : '$n днів';

/// "1 міс.", "3 міс." for a freezer time given in days.
String monthsText(int days) => '${(days / 30).round().clamp(1, 24)} міс.';
