import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/s_s9a.dart';
import '../../../core/widgets/widgets.dart';
import '../../family/domain/family.dart';
import '../../recipes/presentation/cover/empty_plate.dart';

/// Most plates drawn; the rest are counted as "+N".
const maxTablePlates = 8;

bool _isGrownUp(MemberType type) => type == MemberType.adult || type == MemberType.senior;

/// "Ваш стіл": a plate for everybody, who they are and the calories together.
class TableCard extends StatelessWidget {
  const TableCard({super.key, required this.family, required this.kcal});

  final FamilySummary family;
  final int kcal;

  static const _plate = 48.0;
  static const _smallPlate = 36.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final members = family.members;
    final grownUps = members.where((m) => _isGrownUp(m.type)).length;
    final rest = members.length - maxTablePlates;

    return OCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            SS9a.yourTable,
            actionLabel: family.isEmpty ? null : SS9a.change,
            onAction: () => context.push('/family'),
          ),
          const SizedBox(height: Gap.sm),
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (family.isEmpty) const EmptyPlate(size: _plate),
              for (final m in members.take(maxTablePlates))
                EmptyPlate(size: _isGrownUp(m.type) ? _plate : _smallPlate),
              if (rest > 0) Text(SS9a.morePlates(rest), style: theme.textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: Gap.md),
          Text(
            family.isEmpty
                ? SS9a.inviteLine
                : SS9a.tableLine(grownUps, members.length - grownUps, kcal),
          ),
          if (family.isEmpty) ...[
            const SizedBox(height: Gap.md),
            FilledButton(
              onPressed: () => context.push('/family'),
              child: const Text(SS9a.addFamily, textAlign: TextAlign.center),
            ),
          ],
        ],
      ),
    );
  }
}
