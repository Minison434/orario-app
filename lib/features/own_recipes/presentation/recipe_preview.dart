import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/s_s7.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/units/quantity_format.dart';
import '../../../core/widgets/widgets.dart';
import '../data/own_recipes_providers.dart';
import '../domain/own_recipe.dart';
import 'draft_bar.dart';
import 'product_picker.dart';
import 'recipe_draft.dart';

/// The saved recipe that already is [draft]: the same link, or without a link
/// the same title and steps.
OwnRecipe? _savedCopy(List<OwnRecipe> own, OwnRecipe draft) {
  final url = draft.videoUrl ?? draft.source?.url;
  for (final r in own) {
    // The draft's own id is replaced by saving, so it is not a second copy.
    if (r.id == draft.id) continue;
    // One link may hold several recipes, so the title has to match too.
    final same = r.title.trim() == draft.title.trim() &&
        (url != null ? r.source?.url == url : listEquals(r.steps, draft.steps));
    if (same) return r;
  }
  return null;
}

/// What was read from a link or a text, to check before saving.
class RecipePreview extends ConsumerStatefulWidget {
  const RecipePreview({super.key, required this.draft, required this.onEdit});

  final RecipeDraft draft;
  final VoidCallback onEdit;

  @override
  ConsumerState<RecipePreview> createState() => _RecipePreviewState();
}

class _RecipePreviewState extends ConsumerState<RecipePreview> {
  bool _busy = false;

  Future<void> _change(int index) async {
    final line = widget.draft.lines[index];
    final picked = await showProductPicker(context, forName: line.written);
    if (picked == null || !mounted) return;
    setState(() {
      widget.draft.lines[index] = DraftLine(
        id: picked.id,
        name: picked.name,
        written: line.written,
        amount: line.amount,
        unit: line.unit,
      );
    });
  }

  void _open(String id) => context.pushReplacement('/recipes/$id');

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final recipe = widget.draft.toOwnRecipe();
    String failure = SS7.saveFailed;
    try {
      // The list may still be loading: a copy must not slip through.
      final own = await ref.read(ownRecipesProvider.future);
      if (!mounted) return;
      if (_savedCopy(own, recipe) != null) {
        setState(() => _busy = false);
        return;
      }
      if (await ref.read(ownRecipesProvider.notifier).save(recipe)) {
        // Stays busy: the screen is being replaced.
        if (mounted) _open(recipe.id);
        return;
      }
      failure = S.ownLimit;
    } on Object {
      // The message below; everything on the screen stays.
    }
    messenger.showSnackBar(SnackBar(content: Text(failure)));
    if (mounted) setState(() => _busy = false);
  }

  String _sourceLine() {
    final source = widget.draft.source;
    switch (source.kind) {
      case SourceKind.video:
        return SS7.fromVideo;
      case SourceKind.site:
        final host = Uri.tryParse(source.url ?? '')?.host ?? '';
        return host.isEmpty ? SS7.fromSiteUnknown : SS7.fromSite(host);
      case SourceKind.text || SourceKind.manual:
        return SS7.fromText;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium!.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final draft = widget.draft;
    final recipe = draft.toOwnRecipe();
    final own = ref.watch(ownRecipesProvider).value ?? const <OwnRecipe>[];
    // While saving, the list may already hold this recipe: do not call it a copy.
    final copy = _busy ? null : _savedCopy(own, recipe);
    final problem = recipe.problem;
    var servings = SS7.servings(recipe.servings);
    var minutes = SS7.minutes(recipe.minutes);
    // Said once when neither was given.
    if (draft.servings == null && draft.minutes != null) servings = SS7.notStated(servings);
    if (draft.minutes == null) minutes = SS7.notStated(minutes);
    final facts = '$servings · $minutes';
    // Known-products lines are ingredients too: they have no price, but their data is known.
    final matched = [for (final (i, l) in draft.lines.indexed) if (l.matched || l.known) (i, l)];
    final unpriced = [for (final (i, l) in draft.lines.indexed) if (!l.matched && !l.known) (i, l)];

    final Widget bar;
    if (copy != null) {
      bar = DraftBar(
        primaryLabel: SS7.openRecipe,
        onPrimary: () => _open(copy.id),
        secondaryLabel: SS7.edit,
        secondaryKey: const ValueKey('preview_edit'),
        onSecondary: widget.onEdit,
      );
    } else if (problem != null) {
      bar = DraftBar(primaryLabel: SS7.edit, primaryKey: const ValueKey('preview_edit'), onPrimary: widget.onEdit);
    } else {
      bar = DraftBar(
        primaryLabel: SS7.save,
        primaryKey: const ValueKey('preview_save'),
        busy: _busy,
        onPrimary: _save,
        secondaryLabel: SS7.edit,
        secondaryKey: const ValueKey('preview_edit'),
        onSecondary: _busy ? null : widget.onEdit,
      );
    }

    Widget heading(String text) => Semantics(header: true, child: Text(text, style: theme.textTheme.titleMedium));

    return OPage(
      title: SS7.previewTitle,
      showBack: true,
      bottomBar: bar,
      children: [
        if (copy != null) ...[
          Text(SS7.alreadySaved, style: theme.textTheme.titleMedium),
          const SizedBox(height: Gap.xl),
        ],
        if (copy == null && problem != null) ...[
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: theme.colorScheme.error),
              const SizedBox(width: Gap.md),
              Expanded(child: Text(problem)),
            ],
          ),
          const SizedBox(height: Gap.xl),
        ],
        Text(_sourceLine(), style: muted),
        if (widget.draft.video != null) Text(SS7.videoLine(widget.draft.video!), style: muted),
        if (recipe.title.isNotEmpty) ...[
          const SizedBox(height: Gap.xs),
          Text(recipe.title, style: theme.textTheme.titleLarge),
        ],
        const SizedBox(height: Gap.xs),
        Text(facts),
        if (matched.isNotEmpty) ...[
          const SizedBox(height: Gap.xl),
          heading(SS7.ingredients),
          for (final (i, l) in matched)
            _LineRow(key: ValueKey('preview_priced_$i'), line: l, onTap: _busy ? null : () => _change(i)),
          if (matched.any((m) => m.$2.known)) Text(SS7.knownNote, style: muted),
        ],
        if (unpriced.isNotEmpty || draft.skipped.isNotEmpty) ...[
          const SizedBox(height: Gap.xl),
          heading(SS7.skippedTitle),
          for (final (i, l) in unpriced)
            _LineRow(
              key: ValueKey('preview_unpriced_$i'),
              line: l,
              onTap: _busy ? null : () => _change(i),
              pick: true,
            ),
          if (unpriced.isNotEmpty) Text(SS7.unpricedNote, style: muted),
          if (draft.skipped.isNotEmpty) ...[
            for (final s in draft.skipped)
              Padding(padding: const EdgeInsets.only(top: Gap.md), child: Text(s)),
            const SizedBox(height: Gap.xs),
            Text(SS7.skippedNote, style: muted),
          ],
        ],
        if (draft.steps.isNotEmpty) ...[
          const SizedBox(height: Gap.xl),
          heading(SS7.steps),
          for (final (i, s) in draft.steps.indexed)
            Padding(padding: const EdgeInsets.only(top: Gap.sm), child: Text('${i + 1}. $s')),
          const SizedBox(height: Gap.sm),
          Text(SS7.stepsNote, style: muted),
        ],
      ],
    );
  }
}

/// Name on the left, amount on the right.
class _LineRow extends StatelessWidget {
  const _LineRow({super.key, required this.line, required this.onTap, this.pick = false});

  final DraftLine line;
  final VoidCallback? onTap;

  /// Shows the button that picks a product.
  final bool pick;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Gap.minTouch),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Gap.xs),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: Gap.md,
                  children: [
                    Text(line.name, style: Theme.of(context).textTheme.bodyLarge),
                    Text(
                      '${formatNumber(line.amount)} ${unitLabel(line.unit)}',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ],
                ),
              ),
              if (pick)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(onPressed: onTap, child: const Text(SS7.pickProduct)),
                ),
            ],
          ),
        ),
      );
}
