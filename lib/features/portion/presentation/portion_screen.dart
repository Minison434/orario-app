import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s9b.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/widgets.dart';
import '../../preferences/presentation/save_guard.dart';
import '../data/portion_providers.dart';
import '../domain/portion_profile.dart';
import 'plate_painter.dart';

String portionGroupLabel(DishGroup g) => switch (g) {
      DishGroup.potatoCutlet => S.portionPotatoCutlet,
      DishGroup.soup => S.portionSoup,
      DishGroup.pasta => S.portionPasta,
      DishGroup.porridge => S.portionPorridge,
      DishGroup.salad => S.portionSalad,
    };

/// "Моя порція": one plate per dish group, a slider changes the amount.
class PortionScreen extends ConsumerWidget {
  const PortionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stored = ref.watch(portionProfileProvider);
    final profile = stored.value ?? const PortionProfile();
    final notifier = ref.read(portionProfileProvider.notifier);
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final loading = !stored.hasValue && !stored.hasError;
    return OPage(
      title: S.portionTitle,
      subtitle: loading ? null : SS9b.average(profile.average),
      actions: [
        IconButton(
          tooltip: S.portionReset,
          icon: const Icon(Icons.restart_alt_rounded),
          onPressed: loading ? null : () => trySave(context, notifier.reset),
        ),
      ],
      children: loading
          ? const [SkeletonList()]
          : [
              if (stored.hasError) ...[
                Text(
                  SS9b.readFailed,
                  style: text.bodyMedium?.copyWith(color: theme.colorScheme.error),
                ),
                const SizedBox(height: Gap.sm),
              ],
              Text(SS9b.portionIntro, style: text.bodyMedium),
              for (final g in DishGroup.values) ...[
                const SizedBox(height: Gap.xl),
                _DishCard(
                  group: g,
                  percent: profile.percentFor(g),
                  onChanged: (p) => trySave(context, () => notifier.setPercent(g, p)),
                ),
              ],
            ],
    );
  }
}

class _DishCard extends StatefulWidget {
  const _DishCard({required this.group, required this.percent, required this.onChanged});

  final DishGroup group;
  final int percent;
  final ValueChanged<int> onChanged;

  @override
  State<_DishCard> createState() => _DishCardState();
}

class _DishCardState extends State<_DishCard> {
  // The value while the finger is on the slider; null otherwise.
  int? _dragging;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final percent = _dragging ?? widget.percent;
    final amount = (widget.group.standardAmount * percent / 100).round();
    final name = portionGroupLabel(widget.group);
    return Row(
      children: [
        Semantics(
          label: S.portionAmount(amount, widget.group == DishGroup.soup, percent),
          child: ExcludeSemantics(
            child: SizedBox(
              width: 72,
              height: 72,
              child: CustomPaint(
                painter: PlatePainter(
                  group: widget.group,
                  percent: percent,
                  rim: scheme.outline,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: Gap.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: text.titleMedium),
              Text(
                S.portionAmount(amount, widget.group == DishGroup.soup, percent),
                style: text.bodyMedium!.copyWith(color: scheme.onSurfaceVariant),
              ),
              // Ten steps; every step is a different plate.
              Slider(
                padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: Gap.sm),
                min: 0,
                max: (portionLevelCount - 1).toDouble(),
                divisions: portionLevelCount - 1,
                value: portionLevelForPercent(percent).toDouble(),
                label: '$percent%',
                semanticFormatterCallback: (v) =>
                    S.portionSliderLabel(name, portionPercentForLevel(v.round())),
                onChanged: (v) =>
                    setState(() => _dragging = portionPercentForLevel(v.round())),
                onChangeEnd: (v) {
                  widget.onChanged(portionPercentForLevel(v.round()));
                  setState(() => _dragging = null);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
