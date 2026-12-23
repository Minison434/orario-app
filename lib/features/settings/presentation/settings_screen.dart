import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/flavor.dart';
import '../../../core/l10n/s_s9a.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/presentation/account_screen.dart';
import '../../profile/presentation/settings_row.dart';
import 'theme_mode_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);

    return OPage(
      title: S.settings,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(S.theme),
            const SizedBox(height: Gap.sm),
            const _ThemePicker(),
            const SizedBox(height: Gap.xl),
            SettingsRow(title: SS9a.about, onTap: () => context.push('/about')),
            const SizedBox(height: Gap.lg),
            const Text(SS9a.approxPrices),
            if (config.isDev) ...[
              const SizedBox(height: Gap.sm),
              Text('Flavor: ${config.flavor.name}'),
            ],
            const SizedBox(height: Gap.x4),
            // The riskiest action sits at the very bottom, away from daily use.
            const DeleteAccountButton(),
          ],
        ),
      ],
    );
  }
}

/// System, light or dark. The segments stand in a column when a row is too narrow.
class _ThemePicker extends ConsumerWidget {
  const _ThemePicker();

  static const _labels = {
    ThemeMode.system: S.themeSystem,
    ThemeMode.light: S.themeLight,
    ThemeMode.dark: S.themeDark,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final style = Theme.of(context).textTheme.labelLarge;
    final scaler = MediaQuery.textScalerOf(context);

    return LayoutBuilder(builder: (context, box) {
      var widest = 0.0;
      for (final label in _labels.values) {
        final painter = TextPainter(
          text: TextSpan(text: label, style: style),
          textDirection: Directionality.of(context),
          textScaler: scaler,
        )..layout();
        widest = math.max(widest, painter.width);
        painter.dispose();
      }
      // Segments are equally wide; each adds its side paddings. No check mark:
      // the fill shows the choice and the three fit in a row on a usual phone.
      final row = (widest + Gap.x2) * _labels.length <= box.maxWidth;
      return SegmentedButton<ThemeMode>(
        direction: row ? Axis.horizontal : Axis.vertical,
        showSelectedIcon: false,
        // A tall stack with round ends would look like an egg.
        style: row
            ? null
            : SegmentedButton.styleFrom(
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(Radius.circular(Radii.card)),
                ),
              ),
        segments: [
          for (final e in _labels.entries)
            ButtonSegment(value: e.key, label: Text(e.value, textAlign: TextAlign.center)),
        ],
        selected: {mode},
        onSelectionChanged: (s) => ref.read(themeModeProvider.notifier).set(s.first),
      );
    });
  }
}
