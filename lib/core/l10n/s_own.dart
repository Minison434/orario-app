/// Texts of the recipes of one's own (Ukrainian, shown to the person).
abstract final class SOwn {
  static const titleShort = 'Дайте рецепту назву (хоча б 2 знаки).';
  static String titleTooLong(int max) => 'Назва задовга: до $max знаків.';
  static String servingsRange(int max) => 'Порцій має бути від 1 до $max.';
  static String minutesRange(int max) => 'Час приготування: від 1 до $max хвилин.';
  static const noLines = 'Додайте хоча б один інгредієнт.';
  static String tooManyLines(int max) => 'Забагато інгредієнтів: до $max.';
  static const lineAmount = 'У кожного інгредієнта має бути кількість більша за нуль.';
  static const noSteps = 'Додайте хоча б один крок приготування.';
  static String tooManySteps(int max) => 'Забагато кроків: до $max.';
  static String stepTooLong(int max) => 'Крок задовгий: до $max знаків.';
  static const videoNotHttps = 'Посилання на відео має починатися з https://';

  /// Shown on a saved recipe that no longer passes the check.
  static const needsFix = 'Потребує правки';
}
