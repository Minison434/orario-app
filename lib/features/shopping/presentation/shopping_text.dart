import '../../../core/l10n/s_s4.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/money/money_format.dart';
import '../../../core/units/quantity_format.dart';
import '../../planner/domain/meal_plan.dart';
import '../data/shopping_providers.dart';
import '../domain/shopping_list.dart';
import 'shopping_amounts.dart';
import 'shopping_screen.dart' show aisleLabel;

/// The shopping list as plain text for a messenger: what is still to buy, by
/// department, with the packs to take. Items already ticked off are left out.
/// Null when there is nothing left to buy.
String? shoppingListText({
  required ShoppingList list,
  required DateRange range,
  required Set<String> checked,
  required String title,
  List<String> extras = const [],
}) {
  final open = [for (final i in list.items) if (!isBought(checked, range, i)) i];
  if (open.isEmpty && extras.isEmpty) return null;
  final remaining = ShoppingList(items: open, hasUnreadLines: list.hasUnreadLines);

  final out = StringBuffer(title);
  for (final entry in remaining.byAisle.entries) {
    out.write('\n\n${aisleLabel(entry.key)}');
    for (final item in entry.value) {
      final amount = item.issue == ShoppingIssue.none && item.packs != null && item.price != null
          ? buyText(item)
          : formatQuantity(item.needed);
      out.write('\n• ${item.name}: $amount');
    }
  }
  if (extras.isNotEmpty) {
    out.write('\n\n${S.extrasTitle}');
    for (final title in extras) {
      out.write('\n• $title');
    }
  }
  if (remaining.purchaseTotal.kopecks > 0) {
    final sum = remaining.purchaseTotal.uah;
    final shown = remaining.hasIssues || remaining.hasUnreadLines ? SS4.atLeast(sum) : sum;
    out.write('\n\n${S.shoppingShareTotal(shown)}');
  }
  return out.toString();
}
