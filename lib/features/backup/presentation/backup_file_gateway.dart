import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where the backup text goes to and comes from.
abstract class BackupFileGateway {
  /// A file picked by the person; otherwise the clipboard.
  bool get usesFiles;

  /// Hands the backup out: true done, false failed, null cancelled.
  Future<bool?> export(String json, {required String fileName});

  /// The text to restore from, or null when there is none (or cancelled).
  /// Files may throw [BackupFileException].
  Future<String?> import();
}

enum BackupFileError { tooLarge, readFailed }

/// The picked file could not be taken.
class BackupFileException implements Exception {
  const BackupFileException(this.error);

  final BackupFileError error;

  @override
  String toString() => 'BackupFileException(${error.name})';
}

/// Android: `BackupChannel.kt` on the channel `orario/backup`.
class FileBackupGateway implements BackupFileGateway {
  static const _channel = MethodChannel('orario/backup');

  @override
  bool get usesFiles => true;

  @override
  Future<bool?> export(String json, {required String fileName}) async {
    try {
      return await _channel.invokeMethod<bool>('save', {'name': fileName, 'text': json});
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<String?> import() async {
    try {
      return await _channel.invokeMethod<String>('open');
    } on PlatformException catch (e) {
      throw BackupFileException(
          e.code == 'too_large' ? BackupFileError.tooLarge : BackupFileError.readFailed);
    } on MissingPluginException {
      throw const BackupFileException(BackupFileError.readFailed);
    }
  }
}

/// Through the clipboard, where there is no file channel: [fileName] is not used.
class ClipboardBackupGateway implements BackupFileGateway {
  const ClipboardBackupGateway();

  @override
  bool get usesFiles => false;

  @override
  Future<bool?> export(String json, {required String fileName}) async {
    try {
      await Clipboard.setData(ClipboardData(text: json));
      return true;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<String?> import() async {
    try {
      return (await Clipboard.getData('text/plain'))?.text;
    } on PlatformException {
      return null;
    }
  }
}

final backupFileGatewayProvider = Provider<BackupFileGateway>(
  (ref) => Platform.isAndroid ? FileBackupGateway() : const ClipboardBackupGateway(),
);
