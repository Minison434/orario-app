import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s9b.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/money/money_format.dart';
import '../../../core/widgets/widgets.dart';
import '../../preferences/presentation/save_guard.dart';
import '../data/family_providers.dart';
import '../domain/family.dart';

String typeLabel(MemberType t) => switch (t) {
      MemberType.adult => S.typeAdult,
      MemberType.teen => S.typeTeen,
      MemberType.child => S.typeChild,
      MemberType.toddler => S.typeToddler,
      MemberType.senior => S.typeSenior,
    };

IconData typeIcon(MemberType t) => switch (t) {
      MemberType.adult => Icons.person_rounded,
      MemberType.teen => Icons.face_rounded,
      MemberType.child => Icons.child_care_rounded,
      MemberType.toddler => Icons.baby_changing_station_rounded,
      MemberType.senior => Icons.elderly_rounded,
    };

/// A member's name, or the kind when no name was given.
String memberTitle(FamilyMember m) => m.name.isEmpty ? typeLabel(m.type) : m.name;

/// The family: who eats and the calories; the share of a portion is in the sheet.
class FamilyScreen extends ConsumerWidget {
  const FamilyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final family = ref.watch(familyProvider);
    final summary = ref.watch(familySummaryProvider);
    final theme = Theme.of(context);
    final text = theme.textTheme;

    final List<Widget> children;
    if (family.hasValue) {
      final members = family.requireValue;
      children = [
        if (members.isEmpty)
          const EmptyState(
            icon: Icons.group_rounded,
            title: SS9b.familyEmptyTitle,
            message: S.familyEmpty,
          )
        else ...[
          for (final m in members)
            _MemberCard(member: m, onTap: () => showMemberSheet(context, ref, member: m)),
          const SizedBox(height: Gap.xl),
          Text(
            SS9b.familyLine(S.portionsFraction(summary.portionUnits), summary.totalKcalGoal),
            style: text.titleSmall,
          ),
        ],
        const SizedBox(height: Gap.xl),
        Text(
          SS9b.familyNote,
          style: text.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ];
    } else if (family.hasError) {
      children = [ErrorState(onRetry: () => ref.invalidate(familyProvider))];
    } else {
      children = const [SkeletonList(count: 3)];
    }

    return OPage(
      title: S.familyTitle,
      bottomBar: ActionBar(
        primaryLabel: S.familyAdd,
        primaryIcon: Icons.add_rounded,
        onPrimary: family.hasValue ? () => showMemberSheet(context, ref) : null,
      ),
      children: children,
    );
  }
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({required this.member, required this.onTap});

  final FamilyMember member;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final m = member;
    final details = [
      if (m.isSelf) S.familySelf else if (m.name.isNotEmpty) typeLabel(m.type),
      '${groupedInt(m.kcalGoal)} ${S.kcal}',
    ].join(' · ');

    return Semantics(
      container: true,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Gap.md),
          child: Row(
            children: [
              Icon(typeIcon(m.type), color: scheme.onSurfaceVariant),
              const SizedBox(width: Gap.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(memberTitle(m), style: theme.textTheme.titleMedium),
                    const SizedBox(height: Gap.xs),
                    Text(
                      details,
                      style: theme.textTheme.bodyMedium!.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Adds a member, or edits [member]. The kind sets the usual share and
/// calories; both can be changed.
Future<void> showMemberSheet(BuildContext context, WidgetRef ref, {FamilyMember? member}) =>
    showOSheetBuilder<void>(context, (_) => MemberSheet(member: member));

class MemberSheet extends ConsumerStatefulWidget {
  const MemberSheet({super.key, this.member});

  final FamilyMember? member;

  @override
  ConsumerState<MemberSheet> createState() => _MemberSheetState();
}

class _MemberSheetState extends ConsumerState<MemberSheet> {
  late MemberType _type = widget.member?.type ?? MemberType.adult;
  late int _percent = widget.member?.percent ?? _type.defaultPercent;
  late int _kcal = widget.member?.kcalGoal ?? _type.defaultKcal;
  late bool _isSelf = widget.member?.isSelf ?? false;
  late final TextEditingController _name = TextEditingController(text: widget.member?.name ?? '');
  bool _busy = false;

  // The sheet covers the snack bar, so the failure is written in the sheet too.
  bool _failed = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _pickType(MemberType t) => setState(() {
        _type = t;
        _percent = t.defaultPercent;
        _kcal = t.defaultKcal;
      });

  Future<void> _write(Future<void> Function() change) async {
    if (_busy) return;
    _busy = true;
    final saved = await trySave(context, change);
    _busy = false;
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop();
    } else {
      setState(() => _failed = true);
    }
  }

  Future<void> _save() {
    final notifier = ref.read(familyProvider.notifier);
    final name = _name.text.trim();
    final member = widget.member;
    return _write(() => member == null
        ? notifier.add(FamilyMember(
            id: notifier.newId(),
            type: _type,
            percent: _percent,
            kcalGoal: _kcal,
            name: name,
            isSelf: _isSelf,
          ))
        : notifier.change(member.copyWith(
            type: _type, percent: _percent, kcalGoal: _kcal, name: name, isSelf: _isSelf)));
  }

  Future<void> _delete() async {
    final member = widget.member;
    if (member == null) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const Text(SS9b.deleteMemberTitle),
        content: Text(SS9b.deleteMemberBody(memberTitle(member))),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text(S.cancel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Theme.of(dialog).colorScheme.error),
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text(S.familyDelete),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await _write(() => ref.read(familyProvider.notifier).remove(member.id));
  }

  Widget _stepper(String label, QtyStepper stepper) => Padding(
        padding: const EdgeInsets.only(top: Gap.sm),
        child: SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Gap.md,
            runSpacing: Gap.xs,
            children: [
              Text(label, style: Theme.of(context).textTheme.bodyLarge),
              stepper,
            ],
          ),
        ),
      );

  /// One press moves by [step] from the current value, so that a value which is
  /// not a multiple of the step is not rounded.
  static int _step(int value, int next, int step, int min, int max) =>
      (value + (next > value ? step : -step)).clamp(min, max);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    return OSheet(
      title: S.familyEdit,
      actionBar: ActionBar(primaryLabel: S.save, onPrimary: _save),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_failed) ...[
            Text(
              SS9b.saveFailed,
              style: text.bodyMedium!.copyWith(color: theme.colorScheme.error),
            ),
            const SizedBox(height: Gap.sm),
          ],
          Text(S.familyType, style: text.titleSmall),
          const SizedBox(height: Gap.sm),
          Wrap(
            spacing: Gap.sm,
            runSpacing: 0,
            children: [
              for (final t in MemberType.values)
                ChoiceChip(
                  label: Text(typeLabel(t)),
                  showCheckmark: true,
                  selected: _type == t,
                  onSelected: (_) => _pickType(t),
                ),
            ],
          ),
          const SizedBox(height: Gap.md),
          TextField(
            controller: _name,
            maxLength: FamilyMember.maxNameLength,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: S.familyName),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(S.familySelf),
            subtitle: const Text(SS9b.selfHint),
            value: _isSelf,
            onChanged: (v) => setState(() => _isSelf = v),
          ),
          _stepper(
            S.familyPercent,
            QtyStepper(
              value: _percent,
              min: minMemberPercent,
              max: maxMemberPercent,
              format: (v) => '$v%',
              semanticsLabel: S.familyPercent,
              onChanged: (next) => setState(() => _percent =
                  _step(_percent, next, 5, minMemberPercent, maxMemberPercent)),
            ),
          ),
          _stepper(
            S.familyKcal,
            QtyStepper(
              value: _kcal,
              min: minMemberKcal,
              max: maxMemberKcal,
              semanticsLabel: S.familyKcal,
              format: (v) => groupedInt(v),
              onChanged: (next) => setState(
                  () => _kcal = _step(_kcal, next, 100, minMemberKcal, maxMemberKcal)),
            ),
          ),
          if (widget.member != null) ...[
            const SizedBox(height: Gap.md),
            Center(
              child: TextButton(
                style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
                onPressed: _delete,
                child: const Text(S.familyDelete),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
