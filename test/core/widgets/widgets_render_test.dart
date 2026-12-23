import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/widgets/widgets.dart';

import 'helpers.dart';

const _long = 'Запечена картопля з куркою, грибами та вершковим соусом';

final _samples = <String, Widget>{
  'OCard raised': OCard(onTap: () {}, child: const Text(_long)),
  'OCard sunken': const OCard(variant: OCardVariant.sunken, child: Text(_long)),
  'OCard hero': OCard(
    variant: OCardVariant.hero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(_long),
        const MoneyText(Money.uah(1493, 90), size: MoneySize.hero),
        const Meter(value: 3, max: 10, label: '3 з 10'),
        FilledButton(onPressed: () {}, child: const Text(_long)),
      ],
    ),
  ),
  'MoneyText hero': const MoneyText(Money.uah(1234567, 90), size: MoneySize.hero, approximate: true),
  'PriceTag': const Wrap(
    children: [
      PriceTag(Money.uah(39, 90), kind: PriceTagKind.best, caption: 'Сільпо'),
      PriceTag(Money.uah(39, 90), kind: PriceTagKind.muted),
      PriceTag(null),
      PriceTag.text('економія 1 493,90 грн на цьому тижні порівняно з іншими'),
    ],
  ),
  'ReceiptCard': const ReceiptCard(
    title: 'Підсумки тижня за вибраним магазином',
    lines: [
      ReceiptLine('Страви', '18'),
      ReceiptLine(_long, '1493,90 грн'),
    ],
    total: ReceiptLine('Разом до сплати', '12493,90 грн'),
    footnote: 'Ціни з сайту магазину, перевірено у грудні.',
    collapsible: true,
  ),
  'ReceiptCard collapsed': const ReceiptCard(
    title: 'Підсумки тижня за вибраним магазином',
    lines: [],
    total: ReceiptLine('Разом', '12493,90 грн'),
    collapsible: true,
    initiallyExpanded: false,
  ),
  'Meter': const Meter(value: 1200, max: 1000, label: '1200 з 1000 грн', title: 'Бюджет тижня'),
  'DayRail': const DayRail(items: [
    DayRailItem(node: DayNode.filled, label: 'Сніданок', child: OCard(child: Text(_long))),
    DayRailItem(node: DayNode.now, label: 'Обід', child: Text(_long)),
    DayRailItem(child: Text(_long)),
  ]),
  'SectionHeader': SectionHeader('Рекомендації із залишків', actionLabel: 'Усі', onAction: () {}),
  'ChipRow': ChipRow<int>(
    items: const [
      ChipItem(value: 1, label: 'Швидкі', count: 12, icon: Icons.bolt_rounded),
      ChipItem(value: 2, label: _long),
    ],
    selected: const {1},
    onTap: (_) {},
  ),
  'QtyStepper': QtyStepper(value: 4, onChanged: (_) {}, format: (v) => '$v порції на родину'),
  'MetaChip': const MetaChip(icon: Icons.schedule_rounded, text: _long),
  'StatusBadge': const Wrap(children: [
    StatusBadge('свій'),
    StatusBadge('з сайту', tone: BadgeTone.green),
    StatusBadge('скоро зіпсується', tone: BadgeTone.tomato),
    StatusBadge('демо', tone: BadgeTone.tag),
  ]),
  'ActionBar': ActionBar(
    primaryLabel: 'Додати все до списку покупок',
    primaryIcon: Icons.add_shopping_cart_rounded,
    onPrimary: () {},
    secondaryLabel: 'Почати готувати',
    onSecondary: () {},
    leading: QtyStepper(value: 2, onChanged: (_) {}),
  ),
  'EmptyState': EmptyState(
    title: 'У плані поки порожньо',
    message: _long,
    actionLabel: 'Скласти план на тиждень',
    onAction: () {},
  ),
  'ErrorState': ErrorState(onRetry: () {}),
  'Skeleton': const Column(children: [Skeleton(), Skeleton(width: 56, height: 56), SkeletonList()]),
  'OSheet': OSheet(
    title: 'Додати страву в план на інший день',
    actionBar: ActionBar(primaryLabel: 'Додати в план', onPrimary: () {}),
    child: const Text(_long),
  ),
};

void main() {
  for (final sample in _samples.entries) {
    for (final theme in themes.entries) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('${sample.key}: ${theme.key}, text x$scale, width 320', (tester) async {
          useScreen(tester);
          await tester.pumpWidget(host(sample.value, theme: theme.value(), textScale: scale));
          // Not pumpAndSettle: the skeleton pulses forever.
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
