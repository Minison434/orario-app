import 'money.dart';

/// Parses user input like "1500", "1 500,50" or "99.9" into [Money].
/// Spaces of any kind, including the non-breaking one that [formatUah] puts
/// between thousands, are ignored.
/// Returns null for empty, negative, zero, malformed or absurd values.
Money? parseUah(String input, {int maxUah = 1000000}) {
  final text = input.trim().replaceAll(RegExp(r'\s'), '').replaceAll(',', '.');
  final match = RegExp(r'^(\d{1,9})(?:\.(\d{1,2}))?$').firstMatch(text);
  if (match == null) return null;
  final hryvnias = int.parse(match.group(1)!);
  final fraction = (match.group(2) ?? '').padRight(2, '0');
  final kopecks = hryvnias * 100 + int.parse(fraction);
  if (kopecks <= 0 || hryvnias > maxUah) return null;
  return Money(kopecks);
}
