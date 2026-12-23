/// Ukrainian strings of the first run, sign-in and "About" screens.
abstract final class SS8 {
  static const brand = 'Orario';
  static const tagline = 'Планує їжу й рахує гроші';

  static String stepOf(int step, int total) => 'Крок $step з $total';
  static String perDay(String amount) => '$amount на день';
  static const saveFailed = 'Не вдалося зберегти. Спробуйте ще раз';

  static const showPassword = 'Показати пароль';
  static const hidePassword = 'Сховати пароль';

  static const budgetOptional = 'Поле можна залишити порожнім';

  static const nameOptional = 'Ім’я (необов’язково)';

  static const guestHint = 'Без акаунта все працює на цьому телефоні.';

  static const licenses = 'Ліцензії';
}
