import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_b3.dart';
import '../../../core/l10n/s_r1.dart';
import '../../../core/l10n/s_s9a.dart';
import '../../../core/widgets/widgets.dart';
import '../../family_group/data/data_scope.dart';
import '../data/backup_service.dart';
import '../domain/backup.dart';
import 'backup_file_gateway.dart';
import 'backup_reload.dart';

/// Copy of the user data out of the app and back.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  /// An action runs: no second one may start.
  bool _busy = false;

  /// Data is being written: the screen may not be left.
  bool _restoring = false;

  /// Why the last text was refused.
  String? _error;

  void _setBusy(bool value) {
    if (mounted) setState(() => _busy = value);
  }

  void _say(ScaffoldMessengerState messenger, String message) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _export() async {
    if (_busy) return;
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(backupServiceProvider);
    final gateway = ref.read(backupFileGatewayProvider);
    _setBusy(true);
    bool? ok = false;
    try {
      final json = await service.create();
      // The local date.
      final date = DateTime.now().toIso8601String().substring(0, 10);
      ok = await gateway.export(json, fileName: 'orario-$date.json');
    } catch (_) {
      ok = false;
    }
    // Null: the person closed the file picker, nothing to say.
    if (ok != null) {
      final files = gateway.usesFiles;
      _say(
        messenger,
        ok
            ? (files ? SS9a.fileSaved : SS9a.copied)
            : (files ? SS9a.fileSaveFailed : SS9a.copyFailed),
      );
    }
    _setBusy(false);
  }

  Future<void> _restore() async {
    if (_busy) return;
    // Taken before any await: the restore must finish even if the screen goes.
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(backupServiceProvider);
    final gateway = ref.read(backupFileGatewayProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      String? text;
      try {
        text = await gateway.import();
      } catch (e) {
        if (!mounted) return;
        if (gateway.usesFiles) {
          setState(() => _error =
              e is BackupFileException && e.error == BackupFileError.tooLarge
                  ? SB3.error(BackupError.tooLarge)
                  : SS9a.fileReadFailed);
          return;
        }
        text = null;
      }
      if (!mounted) return;
      if (gateway.usesFiles) {
        // Null: the person closed the file picker.
        if (text == null) return;
        if (text.trim().isEmpty) {
          setState(() => _error = SS9a.notOurCopy);
          return;
        }
      } else if (text == null || text.trim().isEmpty) {
        _say(messenger, SS9a.clipboardEmpty);
        return;
      }
      final BackupPreview preview;
      try {
        preview = previewBackup(text);
      } on BackupException catch (e) {
        setState(() => _error =
            e.error == BackupError.notABackup ? SS9a.notOurCopy : SB3.error(e.error));
        return;
      } catch (_) {
        setState(() => _error = SB3.error(BackupError.damaged));
        return;
      }
      if (!await _confirm(preview, files: gateway.usesFiles, text: text) || !mounted) return;

      setState(() => _restoring = true);
      var ok = false;
      try {
        await service.restore(text);
        ok = true;
      } catch (_) {
        ok = false;
      } finally {
        await reloadRestoredData(container);
      }
      _say(messenger, ok ? SS9a.restored : SS9a.restoreFailed);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _restoring = false;
        });
      }
    }
  }

  Future<bool> _confirm(BackupPreview preview, {required bool files, required String text}) async {
    final ok = await showOSheetBuilder<bool>(context, (sheet) {
      // A second tap during the closing animation must not pop the screen.
      void close(bool value) {
        if (ModalRoute.of(sheet)?.isCurrent ?? false) Navigator.pop(sheet, value);
      }

      final created = preview.createdAt;
      final unreadable = backupHasUnreadable(text);
      return OSheet(
        title: SS9a.previewTitle,
        actionBar: ActionBar(
          primaryLabel: SS9a.restore,
          onPrimary: () => close(true),
          secondaryLabel: SS9a.cancel,
          onSecondary: () => close(false),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(SS9a.ownRecipes(preview.ownRecipes)),
            Text(SS9a.planDays(preview.planDays)),
            if (created != null) Text(SS9a.createdAt(created.toLocal())),
            const SizedBox(height: Gap.md),
            const Text(SS9a.replaceNote),
            const SizedBox(height: Gap.sm),
            Text(files ? SB3.photosNotIncluded : SS9a.photosNotInCopy),
            if (unreadable) ...[
              const SizedBox(height: Gap.sm),
              Text(SS9a.unreadableNote),
            ],
          ],
        ),
      );
    });
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final shared = ref.watch(sharedPlanProvider);
    final files = ref.watch(backupFileGatewayProvider).usesFiles;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium!.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return PopScope(
      canPop: !_restoring,
      child: OPage(
        title: SR1.backup,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OCard(
                variant: OCardVariant.sunken,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(files ? SB3.photosNotIncluded : SS9a.photosNotInCopy),
                    const SizedBox(height: Gap.sm),
                    Text(files ? SB3.notEncrypted : SS9a.notEncrypted),
                  ],
                ),
              ),
              if (shared) ...[
                const SizedBox(height: Gap.md),
                Text(SS9a.sharedNote, style: muted),
              ],
              const SizedBox(height: Gap.xl),
              FilledButton(
                onPressed: _busy ? null : _export,
                child: Text(files ? SS9a.saveFile : SS9a.copy, textAlign: TextAlign.center),
              ),
              if (!files) ...[
                const SizedBox(height: Gap.sm),
                Text(SS9a.copyHint, style: muted, textAlign: TextAlign.center),
              ],
              const SizedBox(height: Gap.x2),
              OutlinedButton(
                onPressed: _busy ? null : _restore,
                child: Text(files ? SS9a.restoreFromFile : SS9a.restoreFromCopied,
                    textAlign: TextAlign.center),
              ),
              if (_restoring) ...[
                const SizedBox(height: Gap.lg),
                const LinearProgressIndicator(semanticsLabel: SS9a.restoring),
              ],
              if (_error != null) ...[
                const SizedBox(height: Gap.lg),
                Semantics(
                  liveRegion: true,
                  child: OCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.error_outline_rounded, color: theme.colorScheme.error),
                        const SizedBox(width: Gap.md),
                        Expanded(child: Text(_error!)),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
