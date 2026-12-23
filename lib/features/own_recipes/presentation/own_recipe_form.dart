import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/images/image_clean.dart';
import '../../../core/l10n/s_own.dart';
import '../../../core/l10n/s_s7.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/units/quantity.dart';
import '../../../core/units/quantity_format.dart';
import '../../../core/widgets/widgets.dart';
import '../../planner/domain/meal_plan.dart';
import '../../planner/presentation/date_labels.dart';
import '../../recipes/data/seed_repository.dart';
import '../../recipes/domain/ingredient.dart';
import '../../recipes/domain/storage.dart';
import '../../recipes/presentation/cover/cover_painter.dart';
import '../../recipes/presentation/cover/cover_spec.dart';
import '../data/own_recipes_providers.dart';
import '../data/photo_store.dart';
import '../domain/known_products.dart';
import '../domain/own_recipe.dart';
import '../domain/recipe_text.dart';
import 'product_picker.dart';
import 'recipe_draft.dart';

export 'product_picker.dart' show PickedProduct, defaultUnitFor, showProductPicker;

/// "1,5" or "1.5" as a number; null when it is not one.
double? parseAmount(String text) => double.tryParse(text.trim().replaceAll(',', '.'));

class _LineEdit {
  _LineEdit({required this.id, required this.name, required this.unit, String amount = ''})
      : amount = TextEditingController(text: amount);

  String id;
  String name;
  Unit unit;
  final TextEditingController amount;

  /// Keeps the field (and its focus) when the row changes its layout.
  final fieldKey = GlobalKey();
}

/// Add a recipe of one's own, or change one ([editId]).
class OwnRecipeForm extends ConsumerStatefulWidget {
  const OwnRecipeForm({
    super.key,
    this.editId,
    this.initialVideo,
    this.draft,
    this.draftIsBaseline = false,
    this.onClose,
  });

  final String? editId;

  /// Video link to start a new recipe with (shared from TikTok).
  final String? initialVideo;

  /// A recipe read from a link or a text to start with.
  final RecipeDraft? draft;

  /// Set when the form is opened from the preview of [draft]: the prefilled draft
  /// is then the baseline, so leaving without changes does not ask.
  final bool draftIsBaseline;

  /// Set when the form is a part of another screen: leaving it calls this.
  final VoidCallback? onClose;

  @override
  ConsumerState<OwnRecipeForm> createState() => _OwnRecipeFormState();
}

class _OwnRecipeFormState extends ConsumerState<OwnRecipeForm> {
  final _title = TextEditingController();
  final _video = TextEditingController();
  final _lines = <_LineEdit>[];
  final _steps = <TextEditingController>[TextEditingController()];
  final _customs = <String, String>{};
  // Lines of the import that could not be read.
  final _skipped = <String>[];
  int _servings = RecipeDraft.defaultServings;
  int _minutes = RecipeDraft.defaultMinutes;
  String _emoji = ownEmojis.first;
  bool _keeps = false;
  int _fridge = 3;
  bool _freezer = false;
  int? _freezerDays;
  OwnVessel? _vessel;
  final _meals = <MealType>{};
  bool _mealsSaid = true;
  String? _pasteNote;
  String? _pasteError;
  bool _loaded = false;
  bool _more = false;
  // Errors are shown after the first try to save.
  bool _tried = false;
  bool _busy = false;
  bool _asking = false;
  // The photo: the saved one (a file name), a new one picked now (kept in memory
  // until the recipe is saved) and whether the saved one is to be removed.
  String? _photoName;
  Uint8List? _photoBytes;
  bool _photoRemoved = false;
  String? _photoError;

  /// What the form had at the start; null while the recipe is loading.
  String? _baseline;

  /// The same for every save of this form, so that saving twice never duplicates.
  late final String _id = widget.editId ?? widget.draft?.id ?? ref.read(ownRecipesProvider.notifier).newId();

  @override
  void initState() {
    super.initState();
    final draft = widget.draft;
    _video.text = draft?.video ?? widget.initialVideo ?? '';
    if (widget.editId == null) _baseline = _snapshot();
    if (draft != null) _fill(draft);
    if (draft != null && widget.draftIsBaseline) _baseline = _snapshot();
  }

  void _fill(RecipeDraft d) {
    _title.text = d.title;
    _servings = d.servings ?? RecipeDraft.defaultServings;
    _minutes = d.minutes ?? RecipeDraft.defaultMinutes;
    for (final l in d.lines) {
      if (!l.matched) _customs[l.id] = l.name;
      _lines.add(_LineEdit(id: l.id, name: l.name, unit: l.unit, amount: formatNumber(l.amount)));
    }
    if (d.steps.isNotEmpty) _setSteps(d.steps);
    _skipped.addAll(d.skipped);
  }

  void _setSteps(List<String> steps) {
    for (final s in _steps) {
      s.dispose();
    }
    _steps
      ..clear()
      ..addAll([for (final s in steps) TextEditingController(text: s)]);
    if (_steps.isEmpty) _steps.add(TextEditingController());
  }

  /// Everything the person can change, to tell whether something would be lost.
  String _snapshot() => jsonEncode([
        _title.text,
        _video.text.trim(),
        _servings,
        _minutes,
        _keeps,
        _fridge,
        _freezer,
        for (final l in _lines) [l.id, l.name, l.amount.text, l.unit.name],
        [for (final s in _steps) if (s.text.trim().isNotEmpty) s.text],
        _skipped,
        [for (final m in MealType.values) if (_meals.contains(m)) m.name],
        _vessel?.name,
        _photoBytes != null,
        _photoRemoved,
      ]);

  bool get _dirty => _baseline != null && _snapshot() != _baseline;

  @override
  void dispose() {
    _title.dispose();
    _video.dispose();
    for (final l in _lines) {
      l.amount.dispose();
    }
    for (final s in _steps) {
      s.dispose();
    }
    super.dispose();
  }

  /// Fills the form from the saved recipe when editing (once).
  void _load(OwnRecipe r, Map<String, Ingredient> catalog) {
    _title.text = r.title;
    _video.text = r.videoUrl ?? '';
    _servings = r.servings;
    _minutes = r.minutes;
    _emoji = r.emoji;
    _keeps = r.storage != null;
    _fridge = r.storage?.fridgeDays ?? 3;
    _freezer = r.storage?.freezerDays != null;
    _freezerDays = r.storage?.freezerDays;
    _customs.addAll(r.customs);
    _photoName = r.photo;
    _vessel = r.vessel;
    _mealsSaid = r.meals != null;
    _meals.addAll(r.meals ?? const {});
    for (final l in r.lines) {
      _lines.add(_LineEdit(
        id: l.ingredientId,
        name: r.customs[l.ingredientId] ?? catalog[l.ingredientId]?.name ?? l.ingredientId,
        unit: l.unit,
        amount: formatNumber(l.amount),
      ));
    }
    _setSteps(r.steps);
    _skipped.addAll(r.skipped);
  }

  Future<void> _pickPhoto() async {
    Uint8List? cleaned;
    try {
      final raw = await ref.read(photoPickerProvider).pick();
      if (raw == null || !mounted) return;
      // Metadata (the place of shooting) is removed before anything is kept.
      cleaned = cleanImage(raw);
    } on Object {
      cleaned = null;
    }
    if (!mounted) return;
    setState(() {
      if (cleaned == null) {
        _photoError = S.ownPhotoBad;
      } else if (cleaned.length > maxPhotoBytes) {
        _photoError = S.ownPhotoBig;
      } else {
        _photoBytes = cleaned;
        _photoRemoved = false;
        _photoError = null;
      }
    });
  }

  /// Fills the form from a recipe pasted as text: title (when empty), ingredients added after the
  /// ones already there, steps (replacing an empty first step). Products the catalog does not have
  /// become products of one's own. Nothing is sent anywhere.
  Future<void> _pasteText() async {
    final text = await showDialog<String>(context: context, builder: (_) => const _PasteDialog());
    if (text == null || text.trim().isEmpty || !mounted) return;
    // The bundled data only: own products of other recipes must not match the pasted lines.
    final seed = await ref.read(baseSeedProvider.future);
    if (!mounted) return;
    final ingredients = seed.ingredients;
    final known = seed.known;
    final r = parseRecipeText(text, {for (final e in ingredients.entries) e.key: e.value.name});
    if (r.isEmpty) {
      setState(() {
        _pasteNote = null;
        _pasteError = S.pasteNothing;
      });
      return;
    }
    setState(() {
      _pasteError = null;
      if (r.title != null && _title.text.trim().isEmpty) _title.text = r.title!;
      var added = 0;
      final unreadBefore = _skipped.length;
      for (final l in r.lines) {
        // No room: the line is kept among the unread ones.
        if (_lines.length >= maxLines) {
          _skipped.add('${l.name} ${waterAmountText(l.amount, l.unit.name)}');
          continue;
        }
        // A product of the known-products dictionary keeps its own name and data, without a price.
        final product = l.ingredientId == null ? known.find(l.name) : null;
        final String id;
        final String name;
        if (product != null) {
          id = '$knownPrefix${product.id}';
          name = product.name;
          _customs[id] = name;
        } else {
          id = l.ingredientId ?? '$customPrefix${DateTime.now().microsecondsSinceEpoch}${_lines.length}';
          if (l.ingredientId == null) _customs[id] = l.name;
          name = ingredients[l.ingredientId]?.name ?? l.name;
        }
        _lines.add(_LineEdit(
          id: id,
          name: name,
          unit: l.unit,
          amount: formatNumber(l.amount),
        ));
        added++;
      }
      if (r.steps.isNotEmpty) {
        if (_steps.every((s) => s.text.trim().isEmpty)) {
          _setSteps(r.steps);
        } else {
          for (final s in r.steps) {
            if (_steps.length < maxSteps) _steps.add(TextEditingController(text: s));
          }
        }
      }
      _skipped.addAll(r.skipped);
      _pasteNote = S.pasteDone(added, r.steps.length, _skipped.length - unreadBefore);
    });
  }

  Future<void> _addIngredient() async {
    final picked = await showProductPicker(context);
    if (picked == null || !mounted) return;
    setState(() {
      if (picked.isCustom) _customs[picked.id] = picked.name;
      _lines.add(_LineEdit(id: picked.id, name: picked.name, unit: picked.unit));
    });
  }

  Future<void> _changeProduct(_LineEdit line) async {
    final picked = await showProductPicker(context, forName: line.name);
    if (picked == null || !mounted || !_lines.contains(line)) return;
    setState(() {
      if (picked.isCustom) _customs[picked.id] = picked.name;
      line.id = picked.id;
      line.name = picked.name;
    });
  }

  /// A product for a line that was not read; the amount stays empty.
  Future<void> _addSkipped(String text) async {
    final picked = await showProductPicker(context, forName: text);
    if (picked == null || !mounted || _lines.length >= maxLines) return;
    setState(() {
      if (picked.isCustom) _customs[picked.id] = picked.name;
      _lines.add(_LineEdit(id: picked.id, name: picked.name, unit: picked.unit));
      _skipped.remove(text);
    });
  }

  List<OwnLine> _ownLines({double fallback = 0}) => [
        for (final l in _lines)
          OwnLine(ingredientId: l.id, amount: parseAmount(l.amount.text) ?? fallback, unit: l.unit),
      ];

  List<String> get _cleanSteps => [for (final s in _steps) s.text.trim()].where((s) => s.isNotEmpty).toList();

  /// The recipe as typed. [amountFallback] stands for an amount that is not a number.
  OwnRecipe _recipe({String? photo, double amountFallback = 0}) {
    final lines = _ownLines(fallback: amountFallback);
    final used = {for (final l in lines) l.ingredientId};
    final video = _video.text.trim();
    final editing = widget.editId != null;
    return OwnRecipe(
      id: _id,
      photo: photo,
      title: _title.text.trim(),
      servings: _servings,
      minutes: _minutes,
      emoji: _emoji,
      lines: lines,
      steps: _cleanSteps,
      storage: _keeps ? Storage(fridgeDays: _fridge, freezerDays: _freezer ? _freezerDays ?? 90 : null) : null,
      videoUrl: video.isEmpty ? null : video,
      source: widget.draft?.source ?? (editing ? null : const RecipeSource(SourceKind.manual)),
      vessel: _vessel,
      meals: !_mealsSaid && _meals.isEmpty ? null : {..._meals},
      customs: {for (final e in _customs.entries) if (used.contains(e.key)) e.key: e.value},
      skipped: capSkipped(_skipped),
    );
  }

  String? _titleError() {
    final t = _title.text.trim();
    if (t.length < 2) return SOwn.titleShort;
    return t.length > maxTitleLength ? SOwn.titleTooLong(maxTitleLength) : null;
  }

  String? _linesError() {
    if (_lines.isEmpty) return SOwn.noLines;
    return _lines.length > maxLines ? SOwn.tooManyLines(maxLines) : null;
  }

  String? _amountError(_LineEdit l) {
    final a = parseAmount(l.amount.text);
    return a == null || !(a > 0) || a > 100000 ? SOwn.lineAmount : null;
  }

  String? _stepError(int i) {
    final steps = _cleanSteps;
    if (i == 0 && steps.isEmpty) return SOwn.noSteps;
    if (i == 0 && steps.length > maxSteps) return SOwn.tooManySteps(maxSteps);
    return _steps[i].text.trim().length > maxStepLength ? SOwn.stepTooLong(maxStepLength) : null;
  }

  String? _servingsError() => _servings < 1 || _servings > 20 ? SOwn.servingsRange(20) : null;

  String? _minutesError() => _minutes < 1 || _minutes > 600 ? SOwn.minutesRange(600) : null;

  String? _videoError() {
    final v = _video.text.trim();
    return v.isNotEmpty && !isValidVideoUrl(v) ? SOwn.videoNotHttps : null;
  }

  void _say(ScaffoldMessengerState messenger, String text) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _save() async {
    if (_busy) return;
    final messenger = ScaffoldMessenger.of(context);
    final recipe = _recipe();
    final problem = validateOwnRecipe(
      title: recipe.title,
      servings: recipe.servings,
      minutes: recipe.minutes,
      lines: recipe.lines,
      steps: recipe.steps,
      videoUrl: recipe.videoUrl,
    );
    if (problem != null) {
      setState(() {
        _tried = true;
        if (_servingsError() != null || _minutesError() != null || _videoError() != null) _more = true;
      });
      _say(messenger, problem);
      return;
    }
    setState(() => _busy = true);
    final notifier = ref.read(ownRecipesProvider.notifier);
    final bytes = _photoBytes;
    final removed = _photoRemoved;
    final oldPhoto = _photoName;
    PhotoStore? store;
    String? newPhoto;
    String? failure;
    try {
      if (bytes != null || removed) store = await ref.read(photoStoreProvider.future);
      if (bytes != null) newPhoto = await store!.save(_id, bytes);
      final photo = removed ? null : newPhoto ?? oldPhoto;
      if (!await notifier.save(recipe.withPhoto(photo))) failure = S.ownLimit;
    } on Object {
      failure = SS7.saveFailed;
    }
    if (failure != null) {
      // Nothing was saved: do not leave the new photo behind.
      final held = mounted && (ref.read(ownRecipesProvider).value?.any((r) => r.photo == newPhoto) ?? false);
      if (newPhoto != null && !held) await store!.delete(newPhoto);
      if (!mounted) return;
      setState(() => _busy = false);
      _say(messenger, failure);
      return;
    }
    // The old photo is not needed when it was replaced or removed.
    if (store != null && oldPhoto != null) await store.delete(oldPhoto);
    if (!mounted) return;
    messenger.hideCurrentSnackBar();
    // Embedded in a screen opened by a direct address there is nothing to pop.
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      context.go('/recipes');
    }
  }

  Future<void> _leave() async {
    if (_busy || _asking) return;
    if (_dirty) {
      _asking = true;
      final leave = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text(SS7.leaveAsk),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text(SS7.stay)),
            TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text(SS7.leave)),
          ],
        ),
      );
      _asking = false;
      if (leave != true || !mounted) return;
    }
    if (widget.onClose case final close?) {
      close();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      context.go('/recipes');
    }
  }

  TextStyle get _muted => Theme.of(context)
      .textTheme
      .bodyMedium!
      .copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

  TextStyle get _errorStyle =>
      Theme.of(context).textTheme.bodyMedium!.copyWith(color: Theme.of(context).colorScheme.error);

  Widget _errorText(String text) => Semantics(liveRegion: true, child: Text(text, style: _errorStyle));

  void _changed(String _) => setState(() {});

  Widget _page(List<Widget> children, {Widget? bottomBar}) => OPage(
        title: widget.editId == null ? S.ownNewTitle : S.ownEditTitle,
        showBack: widget.onClose != null ? true : null,
        bottomBar: bottomBar,
        children: children,
      );

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: widget.onClose == null && !_busy && !_dirty,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _leave();
        },
        child: _content(),
      );

  Widget _content() {
    final seed = ref.watch(seedDataProvider);
    final own = ref.watch(ownRecipesProvider);

    // When editing, wait for the data and fill the form once.
    if (widget.editId != null && !_loaded) {
      final data = seed.value;
      final list = own.value;
      if (data == null || list == null) {
        if (seed.hasError || own.hasError) {
          return _page([
            ErrorState(onRetry: () {
              ref.invalidate(ownRecipesProvider);
              ref.invalidate(baseSeedProvider);
              ref.invalidate(seedDataProvider);
            }),
          ]);
        }
        return _page(const [SkeletonList()]);
      }
      final r = list.where((x) => x.id == widget.editId).firstOrNull;
      if (r == null) return _page(const [EmptyState(title: SS7.notFound)]);
      _load(r, data.ingredients);
      _loaded = true;
      _baseline = _snapshot();
    }

    final notes = _notes();
    final blocks = <Widget>[
      if (notes.isNotEmpty) _column(notes),
      _column([
        if (widget.editId == null) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('paste_text'),
              onPressed: _pasteText,
              icon: const Icon(Icons.content_paste_rounded),
              label: const Text(S.pasteButton),
            ),
          ),
          if (_pasteNote != null) Text(_pasteNote!, style: _muted),
          if (_pasteError != null) _errorText(_pasteError!),
          const SizedBox(height: Gap.sm),
        ],
        TextField(
          controller: _title,
          maxLength: maxTitleLength,
          textCapitalization: TextCapitalization.sentences,
          onChanged: _changed,
          decoration: InputDecoration(
            labelText: S.ownName,
            counterText: '',
            errorText: _tried ? _titleError() : null,
            errorMaxLines: 4,
          ),
        ),
      ]),
      _column([
        const SectionHeader(S.ownIngredients),
        for (final l in _lines) _productRow(l),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _lines.length < maxLines ? _addIngredient : null,
            icon: const Icon(Icons.add_rounded),
            label: const Text(S.ownAddIngredient),
          ),
        ),
        if (_tried && _linesError() != null) _errorText(_linesError()!),
      ]),
      if (_skipped.isNotEmpty) _skippedBlock(),
      _column([
        const SectionHeader(S.ownSteps),
        for (final (i, c) in _steps.indexed) _stepRow(i, c),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _steps.length < maxSteps ? () => setState(() => _steps.add(TextEditingController())) : null,
            icon: const Icon(Icons.add_rounded),
            label: const Text(S.ownAddStep),
          ),
        ),
      ]),
      _column([
        _moreRow(),
        if (_more) ...[const SizedBox(height: Gap.md), ..._moreBlocks()],
      ]),
    ];

    return _page(
      [
        // One column: a field scrolled away keeps its state.
        _column([
          for (final (i, b) in blocks.indexed) ...[if (i > 0) const SizedBox(height: Gap.xl), b],
        ]),
      ],
      bottomBar: ActionBar(primaryLabel: S.ownSave, onPrimary: _busy ? null : _save),
    );
  }

  Widget _column(List<Widget> children) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);

  /// What the person should know about a video or an import without ingredients.
  List<Widget> _notes() {
    final d = widget.draft;
    if (d != null && d.lines.isNotEmpty) return const [];
    if (d == null && (widget.editId != null || widget.initialVideo == null)) return const [];
    final raw = d?.rawText;
    final failed = raw != null || d?.source.kind == SourceKind.site;
    final video = _video.text.trim();
    return [
      Text(failed ? SS7.notParsed : SS7.videoKept, style: Theme.of(context).textTheme.titleSmall),
      // With the extra fields open the link is in its own field.
      if (video.isNotEmpty && !_more) ...[const SizedBox(height: Gap.xs), Text(video, style: _muted)],
      if (raw != null) ...[
        const SizedBox(height: Gap.sm),
        OCard(
          variant: OCardVariant.sunken,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(SS7.pastedText, style: _muted),
              const SizedBox(height: Gap.sm),
              SelectableText(raw),
            ],
          ),
        ),
      ],
    ];
  }

  Widget _productRow(_LineEdit l) => LayoutBuilder(
        key: ObjectKey(l),
        builder: (context, box) {
          final theme = Theme.of(context);
          final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final error = _tried ? _amountError(l) : null;
          // Two lines on a narrow screen, with large text, or to make room for the error.
          final stacked = error != null || box.maxWidth < 340 * scale;
          final name = InkWell(
            onTap: () => _changeProduct(l),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Gap.minTouch),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.name, style: theme.textTheme.bodyLarge),
                  if (l.id.startsWith(knownPrefix))
                    Text(SS7.knownNote, style: _muted)
                  else if (l.id.startsWith(customPrefix))
                    Text(S.ownCustomNote, style: _muted),
                ],
              ),
            ),
          );
          final amount = TextField(
            key: l.fieldKey,
            controller: l.amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: _changed,
            decoration: InputDecoration(hintText: S.ownAmount, isDense: true, errorText: error, errorMaxLines: 4),
          );
          final unit = DropdownButton<Unit>(
            value: l.unit,
            itemHeight: null,
            underline: const SizedBox.shrink(),
            items: [for (final u in Unit.values) DropdownMenuItem(value: u, child: Text(unitLabel(u)))],
            onChanged: (u) => setState(() => l.unit = u ?? l.unit),
          );
          final remove = IconButton(
            tooltip: SS7.removeProduct,
            icon: const Icon(Icons.close_rounded),
            onPressed: () => setState(() {
              _lines.remove(l);
              l.amount.dispose();
            }),
          );
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: Gap.xs),
            child: stacked
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [Expanded(child: name), remove]),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [Expanded(child: amount), const SizedBox(width: Gap.md), unit],
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(child: name),
                      const SizedBox(width: Gap.sm),
                      SizedBox(width: Gap.x4 * 2, child: amount),
                      const SizedBox(width: Gap.sm),
                      unit,
                      remove,
                    ],
                  ),
          );
        },
      );

  Widget _skippedBlock() => _column([
        const SectionHeader(SS7.skippedTitle),
        for (final (i, s) in _skipped.indexed)
          Row(
            children: [
              Expanded(child: Text(s)),
              TextButton(
                onPressed: _lines.length < maxLines ? () => _addSkipped(s) : null,
                child: const Text(SS7.add),
              ),
              IconButton(
                tooltip: SS7.dismissLine,
                icon: const Icon(Icons.close_rounded),
                onPressed: () => setState(() => _skipped.removeAt(i)),
              ),
            ],
          ),
      ]);

  Widget _stepRow(int i, TextEditingController c) => Padding(
        key: ObjectKey(c),
        padding: const EdgeInsets.symmetric(vertical: Gap.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: c,
                minLines: 2,
                maxLines: 6,
                maxLength: maxStepLength,
                textCapitalization: TextCapitalization.sentences,
                onChanged: _changed,
                decoration: InputDecoration(
                  hintText: S.ownStepHint(i + 1),
                  counterText: '',
                  errorText: _tried ? _stepError(i) : null,
                  errorMaxLines: 4,
                ),
              ),
            ),
            if (_steps.length > 1)
              IconButton(
                tooltip: SS7.removeStep,
                icon: const Icon(Icons.close_rounded),
                onPressed: () => setState(() {
                  _steps.remove(c);
                  c.dispose();
                }),
              ),
          ],
        ),
      );

  Widget _moreRow() => Semantics(
        button: true,
        expanded: _more,
        child: InkWell(
          key: const ValueKey('form_more'),
          onTap: () => setState(() => _more = !_more),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Gap.minTouch),
            child: Row(
              children: [
                Expanded(child: Text(SS7.more, style: Theme.of(context).textTheme.titleLarge)),
                Icon(_more ? Icons.expand_less_rounded : Icons.expand_more_rounded),
              ],
            ),
          ),
        ),
      );

  /// A name and its control, on two lines when they do not fit.
  Widget _labeled(String label, Widget control, [String? error]) => _column([
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Gap.md,
          runSpacing: Gap.sm,
          children: [Text(label, style: Theme.of(context).textTheme.bodyLarge), control],
        ),
        if (error != null) _errorText(error),
      ]);

  List<Widget> _moreBlocks() {
    final heading = Theme.of(context).textTheme.titleMedium;
    final blocks = <Widget>[
      _PhotoBlock(
        bytes: _photoBytes,
        name: _photoRemoved ? null : _photoName,
        cover: _cover(),
        error: _photoError,
        onPick: _pickPhoto,
        onRemove: () => setState(() {
          _photoBytes = null;
          _photoRemoved = true;
          _photoError = null;
        }),
      ),
      _column([
        Text(SS7.vesselTitle, style: heading),
        const SizedBox(height: Gap.sm),
        ChipRow<OwnVessel>(
          items: [for (final v in OwnVessel.values) ChipItem(value: v, label: SS7.vessel(v.name))],
          selected: {?_vessel},
          onTap: (v) => setState(() => _vessel = v),
        ),
      ]),
      _labeled(
        S.ownServings,
        QtyStepper(
          value: _servings,
          min: math.min(1, _servings),
          max: math.max(20, _servings),
          semanticsLabel: S.ownServings,
          onChanged: (v) => setState(() => _servings = v),
        ),
        _tried ? _servingsError() : null,
      ),
      _labeled(
        S.ownMinutes,
        QtyStepper(
          value: _minutes,
          min: math.min(5, _minutes),
          max: math.max(600, _minutes),
          semanticsLabel: S.ownMinutes,
          // Five minutes at a time.
          onChanged: (v) => setState(() => _minutes = (_minutes + (v > _minutes ? 5 : -5)).clamp(1, 600)),
        ),
        _tried ? _minutesError() : null,
      ),
      _column([
        Text(SS7.mealsTitle, style: heading),
        const SizedBox(height: Gap.sm),
        ChipRow<MealType>(
          items: [for (final m in MealType.values) ChipItem(value: m, label: mealLabel(m))],
          selected: _meals,
          onTap: (m) => setState(() {
            _mealsSaid = true;
            if (!_meals.remove(m)) _meals.add(m);
          }),
        ),
      ]),
      _column([
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text(S.ownKeeps),
          value: _keeps,
          onChanged: (v) => setState(() => _keeps = v),
        ),
        if (_keeps) ...[
          _labeled(
            S.ownFridge,
            QtyStepper(
              value: _fridge,
              min: 1,
              max: math.max(5, _fridge),
              semanticsLabel: S.ownFridge,
              onChanged: (v) => setState(() => _fridge = v),
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(S.ownFreezer),
            value: _freezer,
            onChanged: (v) => setState(() => _freezer = v),
          ),
        ],
      ]),
      TextField(
        controller: _video,
        keyboardType: TextInputType.url,
        onChanged: _changed,
        decoration: InputDecoration(
          labelText: S.ownVideo,
          hintText: S.ownVideoHint,
          errorText: _tried ? _videoError() : null,
          errorMaxLines: 4,
        ),
      ),
    ];
    return [
      for (final (i, b) in blocks.indexed) ...[if (i > 0) const SizedBox(height: Gap.xl), b],
    ];
  }

  /// The drawn cover of the recipe as typed, in the chosen vessel.
  Widget _cover() => ExcludeSemantics(
        child: CustomPaint(
          key: const ValueKey('form_cover'),
          painter: CoverPainter(
            spec: coverSpecFor(_recipe(amountFallback: 1).toRecipe()),
            brightness: Theme.of(context).brightness,
          ),
        ),
      );
}

/// The dialog with a big text field for a pasted recipe. It owns its controller.
class _PasteDialog extends StatefulWidget {
  const _PasteDialog();

  @override
  State<_PasteDialog> createState() => _PasteDialogState();
}

class _PasteDialogState extends State<_PasteDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text(S.pasteButton),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(S.pasteHint, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: Gap.sm),
              TextField(
                key: const ValueKey('paste_field'),
                controller: _controller,
                autofocus: true,
                minLines: 6,
                maxLines: 12,
                maxLength: 6000,
                keyboardType: TextInputType.multiline,
                decoration: const InputDecoration(hintText: S.pastePlaceholder),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text(S.cancel)),
          FilledButton(
            key: const ValueKey('paste_confirm'),
            onPressed: () => Navigator.of(context).pop(_controller.text),
            child: const Text(S.pasteRead),
          ),
        ],
      );
}

/// The picture of the recipe in the form (the photo, else the drawn cover) and the buttons.
class _PhotoBlock extends ConsumerWidget {
  const _PhotoBlock({
    required this.bytes,
    required this.name,
    required this.cover,
    required this.error,
    required this.onPick,
    required this.onRemove,
  });

  final Uint8List? bytes;
  final String? name;
  final Widget cover;
  final String? error;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    var preview = cover;
    if (bytes != null) {
      preview = Image.memory(bytes!, fit: BoxFit.cover);
    } else if (name != null) {
      // The folder is asked for only when a photo is saved.
      final dir = ref.watch(photoDirProvider).value;
      if (dir != null) {
        preview = Image.file(
          File('$dir/$name'),
          fit: BoxFit.cover,
          cacheWidth: 800,
          errorBuilder: (_, _, _) => cover,
        );
      }
    }
    final has = bytes != null || name != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(Radii.field),
          child: SizedBox(height: 180, width: double.infinity, child: preview),
        ),
        const SizedBox(height: Gap.sm),
        Wrap(
          spacing: Gap.sm,
          children: [
            TextButton.icon(
              onPressed: onPick,
              icon: const Icon(Icons.photo_library_rounded),
              label: Text(has ? S.ownPhotoChange : S.ownPhotoPick),
            ),
            if (has)
              TextButton.icon(
                onPressed: onRemove,
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text(S.ownPhotoRemove),
              ),
          ],
        ),
        if (error != null) Text(error!, style: theme.textTheme.bodyMedium!.copyWith(color: theme.colorScheme.error)),
        Text(
          SS7.photoNote,
          style: theme.textTheme.bodySmall!.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
