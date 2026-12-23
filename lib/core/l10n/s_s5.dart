/// Texts of cooking mode (S5).
abstract final class SS5 {
  static const close = 'Закрити';
  static String step(int i, int n) => 'Крок $i / $n';
  static String progress(int i, int n) => 'Крок $i з $n';
  static const forStep = 'Для цього кроку';
  static const rest = 'Решта';
  static const noSteps = 'У рецепті немає кроків';

  static const pause = 'Пауза';
  static const resume = 'Продовжити';
  static const reset = 'Скинути';
  static const stopDone = 'Зупинити';
  static String timerBody(String label) => 'Таймер $label: час вийшов';

  static const noNotifications = 'Таймер не задзвонить у фоні';
  static const allow = 'Дозволити';
  static const inexact = 'Таймер може спізнитися';
  static const enable = 'Увімкнути';
  static const keepScreenOn = 'Тримайте екран увімкненим';

  static String timerRunning(String title, String time) => 'Таймер іде: $title, до $time';
  static String timerPaused(String title) => 'Таймер на паузі: $title';
  static const stopTimers = 'Зупинити';
  static const openTimers = 'Відкрити';

  static const leaveTitle = 'Таймер ще йде. Вийти?';
  static const leaveWillRing = 'Таймер задзвонить, коли час вийде.';
  static const leaveWontRing =
      'Без сповіщень таймер не задзвонить, але лишиться тут, поки застосунок відкритий.';
  static const leavePaused = 'Таймер на паузі збережеться, поки застосунок відкритий.';
  static const stay = 'Залишитися';
  static const leave = 'Вийти';
  static const stopAndLeave = 'Зупинити й вийти';

  static const enjoy = 'Смачного';
  static const share = 'Поділитися';
}
