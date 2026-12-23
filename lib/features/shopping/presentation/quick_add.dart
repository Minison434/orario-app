import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s6.dart';
import '../../own_recipes/domain/ingredient_line.dart';
import '../../own_recipes/domain/recipe_text.dart';
import '../../recipes/data/seed_repository.dart';
import '../data/extra_items_provider.dart';
import '../domain/extra_items.dart';

/// One position typed by the person: the typed text and the title to save.
class QuickAddPiece {
  const QuickAddPiece({required this.raw, required this.title});

  final String raw;
  final String title;
}

// A new line, ";" or a comma that is not a decimal comma between two digits.
final _separator = RegExp(r'[\n;]|(?<!\d),|,(?!\d)');

/// Splits [input] into positions. A position is rewritten to "Name — amount"
/// only when nothing of the typed text gets lost; otherwise it stays as typed.
/// [catalog] maps ingredient ids to names.
List<QuickAddPiece> parseQuickAdd(String input, {Map<String, String> catalog = const {}}) => [
      for (final part in input.split(_separator))
        if (part.trim().isNotEmpty) QuickAddPiece(raw: part.trim(), title: _title(part.trim(), catalog)),
    ];

// Text whose meaning the line parser would change or cut.
final _lossy = <RegExp>[
  RegExp(r'\('),
  RegExp(r'\d\s*[-–—]\s*(\d|½)'), // a range keeps only its upper end
  RegExp(r'\p{L}[-–—]\d', unicode: true), // "Омега-3" is a name
  RegExp(r'\d\s*(в|in)\s+\d', caseSensitive: false), // "3 в 1"
  RegExp(r'^[-–—•*\s]*[\d.,/ ½]+%'), // "2,5% молоко" is not an amount
  RegExp(r'(?<!\p{L})(банк\p{L}*|бан|б)(?![\p{L}])', unicode: true), // cans become pieces
];

// A number glued to a word: fine for "200г", not for "7UP".
final _glued = RegExp(r'^[-–—•*\s]*[\d.,/]*[\d½](?!шт)\p{L}', unicode: true);

String _title(String raw, Map<String, String> catalog) {
  if (_lossy.any((re) => re.hasMatch(raw))) return raw;
  final parsed = parseIngredientLine(raw);
  if (parsed == null) return raw;
  if (parsed.unit == 'pcs' && _glued.hasMatch(raw)) return raw;
  // More than two decimals would be rounded away ("1/3").
  final hundredths = parsed.amount * 100;
  if ((hundredths - hundredths.roundToDouble()).abs() > 1e-6) return raw;

  String? name;
  if (!parsed.name.contains(' ')) {
    final id = matchCatalog(parsed.name, catalog);
    if (id != null) name = catalog[id];
  }
  name ??= parsed.name[0].toUpperCase() + parsed.name.substring(1);
  final title = '$name — ${waterAmountText(parsed.amount, parsed.unit)}';
  return title.length > maxExtraTitle ? raw : title;
}

/// What happened to a typed text.
typedef QuickAddResult = ({int added, List<String> failed});

/// Adds every position of [input] to the hand-made list. [QuickAddResult.failed]
/// holds the typed text of those that could not be added.
Future<QuickAddResult> addQuickPieces(WidgetRef ref, String input) async {
  final ingredients = ref.read(seedDataProvider).value?.ingredients;
  final catalog = {
    if (ingredients != null)
      for (final i in ingredients.values) i.id: i.name,
  };
  final notifier = ref.read(extraItemsProvider.notifier);
  var added = 0;
  final failed = <String>[];
  for (final piece in parseQuickAdd(input, catalog: catalog)) {
    var ok = false;
    try {
      ok = await notifier.add(piece.title);
    } catch (_) {
      // Any storage error: the text stays with the person.
    }
    if (ok) {
      added++;
    } else {
      failed.add(piece.raw);
    }
  }
  return (added: added, failed: failed);
}

/// Tells how many positions were added and how many stayed.
void showQuickAddResult(ScaffoldMessengerState messenger, QuickAddResult result) {
  final text = [
    if (result.added > 0) SS6.added(result.added),
    if (result.failed.isNotEmpty) SS6.addFailed(result.failed.length),
  ].join('. ');
  if (text.isEmpty) return;
  messenger
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// The field above the list: "молоко, хліб, 10 яєць".
class QuickAddField extends ConsumerStatefulWidget {
  const QuickAddField({super.key});

  @override
  ConsumerState<QuickAddField> createState() => _QuickAddFieldState();
}

class _QuickAddFieldState extends ConsumerState<QuickAddField> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  bool _busy = false;

  @override
  void dispose() {
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || _controller.text.trim().isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    final result = await addQuickPieces(ref, _controller.text);
    if (!mounted) return;
    _controller.text = result.failed.join('\n');
    setState(() => _busy = false);
    showQuickAddResult(messenger, result);
  }

  /// The "+" of the field: with nothing typed it only puts the cursor there.
  void _add() {
    if (_controller.text.trim().isEmpty) {
      _focus.requestFocus();
    } else {
      _submit();
    }
  }

  @override
  Widget build(BuildContext context) => TextField(
        key: const ValueKey('quick_add'),
        controller: _controller,
        focusNode: _focus,
        readOnly: _busy,
        minLines: 1,
        maxLines: 4,
        keyboardType: TextInputType.multiline,
        textInputAction: TextInputAction.done,
        textCapitalization: TextCapitalization.sentences,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          hintText: SS6.quickAddHint,
          hintMaxLines: 3,
          suffixIcon: IconButton(
            key: const ValueKey('extra_add_top'),
            tooltip: SS6.quickAddButton,
            icon: const Icon(Icons.add_rounded),
            onPressed: _busy ? null : _add,
          ),
        ),
      );
}
