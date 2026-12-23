import '../../../core/l10n/strings.dart';

/// A recipe as plain text for a messenger.
String recipeShareText({
  required String title,
  required int servings,
  required int minutes,
  required List<String> ingredients,
  required List<String> steps,
}) {
  final cleanTitle = title.trim();
  final cleanIngredients = ingredients.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  final cleanSteps = steps.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  final servingsWord = _servingsWord(servings);
  final timeStr = formatMinutes(minutes);

  final buffer = StringBuffer()
    ..write(cleanTitle)
    ..write('\n')
    ..write('$servings $servingsWord · $timeStr');

  if (cleanIngredients.isNotEmpty) {
    buffer.write('\n\nІнгредієнти:');
    for (final ing in cleanIngredients) {
      buffer.write('\n• $ing');
    }
  }

  if (cleanSteps.isNotEmpty) {
    buffer.write('\n\nПриготування:');
    for (var i = 0; i < cleanSteps.length; i++) {
      buffer.write('\n${i + 1}. ${cleanSteps[i]}');
    }
  }

  return buffer.toString();
}

String _servingsWord(int n) {
  final lastTwo = n % 100;
  if (lastTwo >= 11 && lastTwo <= 14) return 'порцій';
  final last = n % 10;
  if (last == 1) return 'порція';
  if (last >= 2 && last <= 4) return 'порції';
  return 'порцій';
}
