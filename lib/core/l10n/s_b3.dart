import '../../features/backup/domain/backup.dart';

/// Ukrainian texts of the backup screens.
abstract final class SB3 {
  static const photosNotIncluded = 'Фото своїх рецептів у файл не входять.';
  static const notEncrypted =
      'Файл не зашифрований і містить імена родини. Тримайте його приватно.';

  static String error(BackupError e) => switch (e) {
        BackupError.notABackup => 'Це не файл резервної копії Orario.',
        BackupError.newerVersion => 'Файл створено новішою версією застосунку. Оновіть застосунок.',
        BackupError.damaged => 'Файл резервної копії пошкоджено, відновлення скасовано.',
        BackupError.tooLarge => 'Файл завеликий для резервної копії.',
      };
}
