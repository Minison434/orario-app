import '../money/money_format.dart';
/// Ukrainian texts of the profile, settings, backup and group screens (S9a).
abstract final class SS9a {
  static const yourTable = 'Ваш стіл';
  static const change = 'Змінити';
  static const addFamily = "Додати сім'ю";
  static const inviteLine = 'Додайте, для кого готуєте';
  static const signIn = 'Увійти';
  static const foodSection = 'Їжа';
  static const moneySection = 'Гроші';
  static const appSection = 'Застосунок';
  static const calorieGoal = 'Ціль калорій';
  static const shops = 'Магазини й адреса';
  static const about = 'Про застосунок';
  static const readError = 'Не вдалося прочитати налаштування';
  static const saveError = 'Не вдалося зберегти';
  static const groupSoon = "Спільний план з'явиться пізніше";
  static const groupLater = 'пізніше';
  static const notSpecified = 'не вказано';

  static String cannot(String list) => 'не можна: $list';
  static const portionDefault = 'стандартна';
  static const noRestrictions = 'без обмежень';

  static const themeSystemShort = 'як у системі';
  static const themeLightShort = 'світла';
  static const themeDarkShort = 'темна';

  static String kcal(int kcal) => '${groupedInt(kcal)} ккал';

  static String kcalPerDay(int kcal) => '${groupedInt(kcal)} ккал на день';

  /// Used for three and more; the list is shown for one or two.
  static String allergenCount(int n) {
    final few = n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 12 || n % 100 > 14);
    return '$n ${_one(n) ? 'алерген' : few ? 'алергени' : 'алергенів'}';
  }

  static bool _one(int n) => n % 10 == 1 && n % 100 != 11;

  static String adults(int n) => '$n ${_one(n) ? 'дорослий' : 'дорослих'}';

  static String children(int n) {
    final few = n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 12 || n % 100 > 14);
    return '$n ${_one(n) ? 'дитина' : few ? 'дитини' : 'дітей'}';
  }

  /// "2 дорослих, 1 дитина · ≈ 5400 ккал на день".
  static String tableLine(int adultCount, int childCount, int kcal) {
    final people = [
      if (adultCount > 0) adults(adultCount),
      if (childCount > 0) children(childCount),
    ].join(', ');
    return '$people · ≈ ${kcalPerDay(kcal)}';
  }

  static String morePlates(int n) => '+$n';

  // Settings.
  static const approxPrices = 'Ціни орієнтовні, у магазині можуть відрізнятися';

  // Backup to a file.
  static const saveFile = 'Зберегти файл';
  static const restoreFromFile = 'Відновити з файлу';
  static const fileSaved = 'Файл збережено';
  static const fileSaveFailed = 'Не вдалося зберегти файл';
  static const fileReadFailed = 'Не вдалося прочитати файл';

  // Backup through the clipboard.
  static const photosNotInCopy = 'Фото своїх рецептів у копію не входять.';
  static const unreadableNote = 'Частина записів у копії пошкоджена й не відновиться. Ваші нинішні дані збережемо окремо.';
  static const copyHint = 'Потім вставте й збережіть у нотатках';
  static const notEncrypted =
      "Копія не зашифрована й містить імена родини. Тримайте її приватно.";
  static const copy = 'Скопіювати копію';
  static const copied = 'Копію скопійовано';
  static const copyFailed = 'Не вдалося скопіювати копію';
  static const restoreFromCopied = 'Відновити зі скопійованого';
  static const clipboardEmpty = 'У буфері немає тексту копії';
  static const notOurCopy = 'Це не копія Orario';
  static const previewTitle = 'Відновити з копії';
  static const replaceNote =
      'Дані з копії замінять ваші. Те, чого в копії немає, лишиться.';
  static const restore = 'Відновити';
  static const cancel = 'Скасувати';
  static const restored = 'Дані відновлено';
  static const restoreFailed = 'Не вдалося відновити. Ваші дані не змінено.';
  static const restoring = 'Відновлюємо дані';
  static const sharedNote =
      'Ви в групі: спільний план і бюджет групи копія не змінює.';

  static String ownRecipes(int n) => 'Своїх рецептів: $n';

  static String planDays(int n) => 'Днів плану: $n';

  static String createdAt(DateTime d) {
    String two(int v) => v.toString().padLeft(2, '0');
    return 'Створено: ${two(d.day)}.${two(d.month)}.${d.year}';
  }
}
