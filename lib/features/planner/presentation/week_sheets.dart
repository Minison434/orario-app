import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s2.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/widgets.dart';
import '../data/planner_providers.dart';
import '../data/week_templates_provider.dart';
import '../domain/copy_week.dart';
import '../domain/meal_plan.dart';
import '../domain/week_template.dart';
import 'date_labels.dart';
import 'plan_actions.dart';

/// A message about a plan change. With [undo] it offers to take it back.
void _showResult(ScaffoldMessengerState messenger, String message, {VoidCallback? undo}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      persist: false,
      duration: const Duration(seconds: 6),
      action: undo == null ? null : SnackBarAction(label: SS2.undo, onPressed: undo),
    ));
}

/// Copies the week of [anchor] to another week.
Future<void> showCopyWeekSheet(BuildContext context, WidgetRef ref, DateTime anchor) async {
  // Taken before any await: the caller may be gone when the sheet closes.
  final messenger = ScaffoldMessenger.of(context);
  final actions = ref.read(weekActionsProvider);
  final picked = await showOSheetBuilder<(DateTime, WeekCopyMode)>(
    context,
    (_) => _CopyWeekSheet(source: anchor),
  );
  if (picked == null) return;
  final (target, mode) = picked;

  var change = const WeekChange();
  if (!await guardPlanSave(
      messenger, () async => change = await actions.copyWeek(anchor, target, mode))) {
    return;
  }
  if (change.isEmpty) {
    _showResult(messenger, change.onlyPastDays ? SS2.daysPassed : SS2.nothingToAdd);
    return;
  }
  _showResult(
    messenger,
    SS2.copiedDishes(change.added.length),
    undo: () => guardPlanSave(messenger, () => actions.undo(change)),
  );
}

/// Saves the week of [anchor] as a template.
Future<void> showSaveTemplateDialog(BuildContext context, WidgetRef ref, DateTime anchor) async {
  final messenger = ScaffoldMessenger.of(context);
  final saved = await showOSheetBuilder<bool>(
    context,
    (_) => _SaveTemplateSheet(anchor: anchor, messenger: messenger),
  );
  if (saved == true) _showResult(messenger, SS2.templateSaved);
}

/// The saved templates, to put one into the week of [anchor].
Future<void> showTemplatesSheet(BuildContext context, WidgetRef ref, DateTime anchor) async {
  final messenger = ScaffoldMessenger.of(context);
  final actions = ref.read(weekActionsProvider);
  final picked = await showOSheetBuilder<(WeekTemplate, WeekCopyMode)>(
    context,
    (_) => _TemplatesSheet(messenger: messenger),
  );
  if (picked == null) return;
  final (template, mode) = picked;

  TemplateApplication? result;
  if (!await guardPlanSave(messenger,
      () async => result = await actions.applyWeekTemplate(template, anchor, mode))) {
    return;
  }
  final change = result!.change;
  final missing = result!.missingRecipeIds;
  final skipped = template.dishes.where((d) => missing.contains(d.recipeId)).length;
  final suffix = skipped == 0 ? '' : ' · ${SS2.skippedDishes(skipped)}';
  if (change.isEmpty) {
    // With every dish skipped the free places are not the reason.
    final reason = change.onlyPastDays
        ? SS2.daysPassed
        : skipped == template.dishes.length
            ? SS2.nothingToAddShort
            : SS2.nothingToAdd;
    _showResult(messenger, '$reason$suffix');
    return;
  }
  _showResult(
    messenger,
    '${SS2.templateApplied}$suffix',
    undo: () => guardPlanSave(messenger, () => actions.undo(change)),
  );
}

/// The two ways to put dishes into a week that may already have some.
class _ModeChoice extends StatelessWidget {
  const _ModeChoice({required this.mode, required this.onChanged});

  final WeekCopyMode mode;
  final ValueChanged<WeekCopyMode> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget option(WeekCopyMode value, String title) {
      final selected = value == mode;
      return Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
            color: selected ? Theme.of(context).colorScheme.primary : null,
          ),
          title: Text(title),
          onTap: () => onChanged(value),
        ),
      );
    }

    return Column(
      children: [
        option(WeekCopyMode.fillEmpty, SS2.fillEmpty),
        option(WeekCopyMode.replace, SS2.replaceAll),
      ],
    );
  }
}

class _CopyWeekSheet extends ConsumerStatefulWidget {
  const _CopyWeekSheet({required this.source});

  final DateTime source;

  @override
  ConsumerState<_CopyWeekSheet> createState() => _CopyWeekSheetState();
}

class _CopyWeekSheetState extends ConsumerState<_CopyWeekSheet> {
  late final DateRange _source = DateRange.week(widget.source);
  late DateTime _target = _weekAfter(_source.start, 1);
  WeekCopyMode _mode = WeekCopyMode.fillEmpty;

  static DateTime _weekAfter(DateTime day, int weeks) =>
      DateTime.utc(day.year, day.month, day.day + 7 * weeks);

  /// The source week itself is never a target.
  void _step(int direction) => setState(() {
        var next = _weekAfter(_target, direction);
        if (next == _source.start) next = _weekAfter(next, direction);
        _target = next;
      });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final plan = ref.watch(mealPlanProvider).value;
    final empty = plan == null || plan.entriesIn(_source).isEmpty;

    return OSheet(
      title: SS2.copyWeek,
      actionBar: ActionBar(
        primaryLabel: SS2.copy,
        onPrimary: empty ? null : () => Navigator.of(context).pop((_target, _mode)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(SS2.copyFrom(rangeTitle(PlanPeriod.week, _source)), style: text.bodyMedium),
          if (empty) ...[
            const SizedBox(height: Gap.sm),
            Text(SS2.weekHasNothing, style: text.bodySmall),
          ],
          const SizedBox(height: Gap.xl),
          Text(SS2.copyTo, style: text.titleSmall),
          Row(
            children: [
              IconButton(
                tooltip: S.prevPeriod,
                onPressed: () => _step(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  rangeTitle(PlanPeriod.week, DateRange.week(_target)),
                  style: text.titleMedium,
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                tooltip: S.nextPeriod,
                onPressed: () => _step(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: Gap.md),
          _ModeChoice(mode: _mode, onChanged: (m) => setState(() => _mode = m)),
        ],
      ),
    );
  }
}

class _SaveTemplateSheet extends ConsumerStatefulWidget {
  const _SaveTemplateSheet({required this.anchor, required this.messenger});

  final DateTime anchor;
  final ScaffoldMessengerState messenger;

  @override
  ConsumerState<_SaveTemplateSheet> createState() => _SaveTemplateSheetState();
}

class _SaveTemplateSheetState extends ConsumerState<_SaveTemplateSheet> {
  final _name = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    _busy = true;
    final plan = ref.read(mealPlanProvider).value;
    final templates = ref.read(weekTemplatesProvider.notifier);
    TemplateSaveResult? result;
    final ok = await guardPlanSave(widget.messenger, () async {
      if (plan == null) throw StateError('The plan is not loaded');
      result = await templates.saveFromWeek(plan, widget.anchor, _name.text);
    });
    _busy = false;
    if (!mounted) return;
    if (ok && result!.error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      // The snack lies under the sheet, so the failure is repeated here.
      _error = !ok
          ? SS2.saveFailed
          : switch (result!.error!) {
              TemplateSaveError.badName => SS2.templateBadName,
              TemplateSaveError.emptyWeek => SS2.weekHasNothing,
              TemplateSaveError.tooMany => SS2.tooManyTemplates,
            };
    });
  }

  @override
  Widget build(BuildContext context) => OSheet(
        title: SS2.saveTemplate,
        actionBar: ActionBar(primaryLabel: S.save, onPrimary: _save),
        child: TextField(
          controller: _name,
          autofocus: true,
          maxLength: maxTemplateNameLength,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: SS2.templateName,
            errorText: _error,
            errorMaxLines: 3,
            counterText: '',
          ),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _save(),
        ),
      );
}

enum _TemplateAction { rename, delete }

/// The list of templates; a tap on one asks how to put it into the week.
class _TemplatesSheet extends ConsumerStatefulWidget {
  const _TemplatesSheet({required this.messenger});

  final ScaffoldMessengerState messenger;

  @override
  ConsumerState<_TemplatesSheet> createState() => _TemplatesSheetState();
}

class _TemplatesSheetState extends ConsumerState<_TemplatesSheet> {
  WeekTemplate? _chosen;
  WeekCopyMode _mode = WeekCopyMode.fillEmpty;
  bool _failed = false;

  Future<void> _change(Future<void> Function() action) async {
    final ok = await guardPlanSave(widget.messenger, action);
    if (mounted) setState(() => _failed = !ok);
  }

  Future<void> _rename(WeekTemplate template) async {
    final templates = ref.read(weekTemplatesProvider.notifier);
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(name: template.name),
    );
    if (name == null || !mounted) return;
    await _change(() async => templates.rename(template.id, name));
  }

  Future<void> _delete(WeekTemplate template) async {
    final templates = ref.read(weekTemplatesProvider.notifier);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const Text(SS2.deleteTemplateTitle),
        content: Text(template.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text(S.cancel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Theme.of(dialog).colorScheme.error),
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text(SS2.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _change(() => templates.remove(template.id));
  }

  @override
  Widget build(BuildContext context) {
    final chosen = _chosen;
    if (chosen != null) {
      return OSheet(
        title: chosen.name,
        actionBar: ActionBar(
          primaryLabel: SS2.apply,
          onPrimary: () => Navigator.of(context).pop((chosen, _mode)),
          secondaryLabel: S.cancel,
          onSecondary: () => setState(() => _chosen = null),
        ),
        child: _ModeChoice(mode: _mode, onChanged: (m) => setState(() => _mode = m)),
      );
    }

    final templates = ref.watch(weekTemplatesProvider);
    final theme = Theme.of(context);
    final Widget content;
    if (templates.hasError) {
      content = ErrorState(onRetry: () => ref.invalidate(weekTemplatesProvider));
    } else if (!templates.hasValue) {
      content = const SkeletonList(count: 2);
    } else if (templates.requireValue.isEmpty) {
      content = Text(SS2.noTemplates, style: theme.textTheme.bodyMedium);
    } else {
      content = Column(
        children: [for (final t in templates.requireValue) _tile(t)],
      );
    }

    return OSheet(
      title: SS2.templates,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_failed)
            Text(
              SS2.saveFailed,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
            ),
          content,
        ],
      ),
    );
  }

  Widget _tile(WeekTemplate template) => ListTile(
        key: ValueKey('template_${template.id}'),
        contentPadding: EdgeInsets.zero,
        title: Text(template.name, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(SS2.autoPlanDishCount(template.dishes.length)),
        onTap: () => setState(() {
          _chosen = template;
          _mode = WeekCopyMode.fillEmpty;
        }),
        trailing: PopupMenuButton<_TemplateAction>(
          tooltip: SS2.templateActions,
          icon: const Icon(Icons.more_vert_rounded),
          onSelected: (action) => switch (action) {
            _TemplateAction.rename => _rename(template),
            _TemplateAction.delete => _delete(template),
          },
          itemBuilder: (menu) => [
            const PopupMenuItem(value: _TemplateAction.rename, child: Text(SS2.rename)),
            PopupMenuItem(
              value: _TemplateAction.delete,
              child: Text(SS2.delete, style: TextStyle(color: Theme.of(menu).colorScheme.error)),
            ),
          ],
        ),
      );
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.name});

  final String name;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _name = TextEditingController(text: widget.name);
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final name = cleanTemplateName(_name.text);
    if (name == null) {
      setState(() => _error = SS2.templateBadName);
      return;
    }
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: const Text(SS2.rename),
        content: TextField(
          controller: _name,
          autofocus: true,
          maxLength: maxTemplateNameLength,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: SS2.templateName,
            errorText: _error,
            errorMaxLines: 3,
            counterText: '',
          ),
          onSubmitted: (_) => _submit(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(S.cancel),
          ),
          TextButton(onPressed: _submit, child: const Text(S.save)),
        ],
      );
}
