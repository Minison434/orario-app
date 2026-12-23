import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s7.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/units/quantity.dart';
import '../../../core/widgets/widgets.dart';
import '../../recipes/data/seed_repository.dart';
import '../../recipes/domain/ingredient.dart';
import '../domain/known_products.dart';
import '../domain/own_recipe.dart';
import '../../../core/l10n/uk_compare.dart';

/// Products that have gramsPerPiece but are still bought by weight by default.
const _gramsByDefault = <String>{
  'cabbage', 'chinese_cabbage', 'cauliflower', 'broccoli', 'mushrooms', 'chicken_fillet',
  'chicken_breast', 'hake', 'mozzarella', 'herring', 'radish', 'pickled_cucumbers',
};

/// The default unit for a product: pieces for what is counted, millilitres for
/// what is poured, grams for the rest.
Unit defaultUnitFor(Ingredient? i) {
  if (i == null) return Unit.g;
  if (i.gramsPerPiece != null && !_gramsByDefault.contains(i.id)) return Unit.pcs;
  if (i.gramsPerLiter != null) return Unit.ml;
  return Unit.g;
}

/// A product chosen in the picker.
class PickedProduct {
  const PickedProduct({required this.id, required this.name, required this.unit, this.isCustom = false});

  final String id;
  final String name;
  final Unit unit;
  final bool isCustom;
}

/// Picks a product from the catalog, or makes one of one's own. [forName] is the
/// ingredient as written, when a line of an imported recipe is being matched.
Future<PickedProduct?> showProductPicker(BuildContext context, {String? forName}) =>
    showOSheetBuilder<PickedProduct>(context, (_) => _ProductPicker(forName: forName));

class _ProductPicker extends ConsumerStatefulWidget {
  const _ProductPicker({this.forName});

  final String? forName;

  @override
  ConsumerState<_ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends ConsumerState<_ProductPicker> {
  String _query = '';

  static Set<String> _starts(String s) => {
        for (final w in s.toLowerCase().split(RegExp(r'[^\p{L}\p{N}]+', unicode: true)))
          if (w.length >= 4) w.substring(0, 4),
      };

  /// A product of the known-products dictionary, as one's own product (without a price).
  PickedProduct _knownPick(Ingredient k) => PickedProduct(
        id: '$knownPrefix${k.id}',
        name: k.name,
        unit: defaultUnitFor(k),
        isCustom: true,
      );

  /// The dictionary product when [name] is one, otherwise a new own product.
  PickedProduct _custom(String name, KnownProducts known) {
    final product = known.find(name);
    if (product != null) return _knownPick(product);
    return PickedProduct(
      id: '$customPrefix${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      unit: Unit.g,
      isCustom: true,
    );
  }

  void _pick(PickedProduct p) => Navigator.of(context).pop(p);

  Widget _product(Ingredient i) => ListTile(
        title: Text(i.name),
        onTap: () => _pick(PickedProduct(id: i.id, name: i.name, unit: defaultUnitFor(i))),
      );

  Widget _knownTile(Ingredient k) => ListTile(
        title: Text(k.name),
        subtitle: const Text(SS7.knownNote),
        onTap: () => _pick(_knownPick(k)),
      );

  static bool _knownMatches(Ingredient k, KnownProducts known, String q) =>
      k.name.toLowerCase().contains(q) ||
      (known.aliases[k.id] ?? const <String>[]).any((a) => a.toLowerCase().contains(q));

  List<Widget> _rows(SeedData data) {
    final forName = widget.forName;
    final known = data.known;
    final typed = _query.trim();
    final q = typed.toLowerCase();
    final all = data.ingredients.values.toList()..sort((a, b) => compareUk(a.name, b.name));
    var found = q.isEmpty ? all : all.where((i) => i.name.toLowerCase().contains(q)).toList();
    final exact = all.any((i) => i.name.toLowerCase() == q);
    var similar = <Ingredient>[];
    if (forName != null && q.isEmpty) {
      final starts = _starts(forName);
      similar = all.where((i) => _starts(i.name).any(starts.contains)).toList();
      found = all.where((i) => !similar.contains(i)).toList();
    }
    final knownFound = q.isEmpty
        ? const <Ingredient>[]
        : (known.products.values.where((k) => _knownMatches(k, known, q)).toList()
          ..sort((a, b) => compareUk(a.name, b.name)));
    return [
      if (forName != null)
        ListTile(
          key: const ValueKey('keep_no_price'),
          leading: const Icon(Icons.money_off_rounded),
          title: const Text(SS7.keepNoPrice),
          onTap: () => _pick(_custom(forName, known)),
        ),
      if (q.isNotEmpty && !exact)
        ListTile(
          leading: const Icon(Icons.add_circle_outline_rounded),
          title: Text(S.ownCustom(typed)),
          subtitle: const Text(S.ownCustomNote),
          onTap: () => _pick(_custom(typed, known)),
        ),
      if (similar.isNotEmpty) ...[
        const SectionHeader(SS7.similar),
        for (final i in similar) _product(i),
        const Divider(),
      ],
      for (final i in found) _product(i),
      for (final k in knownFound) _knownTile(k),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final seed = ref.watch(baseSeedProvider);
    final forName = widget.forName;
    final media = MediaQuery.of(context);
    final height = (media.size.height - media.viewInsets.bottom) * 0.65;

    return OSheet(
      title: S.ownPickTitle,
      child: SizedBox(
        height: height < 240 ? 240 : height,
        child: seed.when(
          loading: () => const SkeletonList(),
          error: (_, _) => ErrorState(onRetry: () => ref.invalidate(baseSeedProvider)),
          data: (data) {
            final rows = _rows(data);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (forName != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Gap.sm),
                    child: Text(SS7.pickFor(forName), maxLines: 2, overflow: TextOverflow.ellipsis),
                  ),
                TextField(
                  autofocus: forName == null,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search_rounded),
                    hintText: S.ownSearchProduct,
                  ),
                ),
                const SizedBox(height: Gap.sm),
                Expanded(
                  child: ListView.builder(itemCount: rows.length, itemBuilder: (_, i) => rows[i]),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
