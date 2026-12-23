import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/s_r1.dart';
import '../../../core/l10n/s_s7.dart';
import '../../../core/widgets/widgets.dart';
import '../../recipes/data/seed_repository.dart';
import '../data/own_recipes_providers.dart';
import '../data/recipe_page_fetcher.dart';
import '../data/recipe_page_providers.dart';
import '../domain/known_products.dart';
import '../domain/recipe_text.dart';
import '../domain/shared_link.dart';
import 'draft_bar.dart';
import 'own_recipe_form.dart';
import 'recipe_draft.dart';
import 'recipe_preview.dart';

/// The longest pasted text.
const _maxText = 6000;

/// The first link to a video (see [isVideoLink]) in [text], or null.
String? socialVideoUrl(String text) {
  for (final match in RegExp(r'https://[^\s<>"]+').allMatches(text)) {
    // Punctuation glued to the end of a link in a sentence is dropped.
    final raw = match.group(0)!.replaceFirst(RegExp(r'[.,;:!?)\]]+$'), '');
    final uri = Uri.tryParse(raw);
    if (uri != null && isVideoLink(uri)) return raw;
  }
  return null;
}

enum _Mode { choose, link, text, preview, form }

/// Adds a recipe: from a link, from text or by hand. Both values come from the route.
class AddRecipeScreen extends ConsumerStatefulWidget {
  const AddRecipeScreen({super.key, this.initialUrl, this.initialText});

  final String? initialUrl;
  final String? initialText;

  @override
  ConsumerState<AddRecipeScreen> createState() => _AddRecipeScreenState();
}

class _AddRecipeScreenState extends ConsumerState<AddRecipeScreen> {
  final _link = TextEditingController();
  final _text = TextEditingController();

  /// What the text field had at the start; the same text needs no warning.
  String _startText = '';
  _Mode _mode = _Mode.choose;

  /// The last parsed recipe that is not saved.
  RecipeDraft? _parsed;

  /// Where the preview goes back to.
  _Mode _inputMode = _Mode.link;

  /// What the form is filled with, and where it goes back to (null leaves the screen).
  RecipeDraft? _formDraft;
  _Mode? _formReturn = _Mode.choose;

  String? _error;
  bool _offerText = false;
  bool _loading = false;

  /// Makes a late answer to an old request ignored.
  int _request = 0;

  bool get _openedWithInput => widget.initialUrl != null || widget.initialText != null;

  @override
  void initState() {
    super.initState();
    final url = widget.initialUrl;
    final text = widget.initialText;
    if (url != null) {
      _link.text = url;
      final social = socialVideoUrl(url);
      if (social == null) {
        _mode = _Mode.link;
      } else {
        _formDraft = RecipeDraft.video(social, id: _newId());
        _formReturn = null;
        _mode = _Mode.form;
      }
    } else if (text != null) {
      _text.text = _cut(text);
      _startText = _text.text;
      _mode = _Mode.text;
    }
  }

  @override
  void dispose() {
    _link.dispose();
    _text.dispose();
    super.dispose();
  }

  static String _cut(String s) => s.length <= _maxText ? s : s.substring(0, _maxText);

  String _newId() => ref.read(ownRecipesProvider.notifier).newId();

  bool get _dirty => _parsed != null || (_text.text.trim().isNotEmpty && _text.text != _startText);

  /// The mode "back" goes to; null leaves the screen.
  _Mode? get _parent => switch (_mode) {
        _Mode.choose => null,
        _Mode.link || _Mode.text => _openedWithInput ? null : _Mode.choose,
        _Mode.preview => _inputMode,
        _Mode.form => _formReturn,
      };

  void _go(_Mode mode) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _request++;
      _loading = false;
      _error = null;
      _offerText = false;
      _mode = mode;
    });
  }

  Future<void> _back() async {
    final parent = _parent;
    if (parent != null) {
      _go(parent);
      return;
    }
    if (_dirty) {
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
      if (leave != true || !mounted) return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      context.go('/recipes');
    }
  }

  void _openForm(RecipeDraft? draft, _Mode back) {
    _formDraft = draft;
    _formReturn = back;
    _go(_Mode.form);
  }

  void _show(RecipeDraft draft, _Mode input) {
    _parsed = draft;
    _inputMode = input;
    // Nothing to check without ingredients: the person adds them in the form.
    if (draft.lines.isEmpty) {
      _openForm(draft, input);
    } else {
      _go(_Mode.preview);
    }
  }

  Future<void> _paste(TextEditingController controller) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final value = data?.text;
    if (!mounted || value == null || value.isEmpty) return;
    setState(() => controller.text = _cut(value));
  }

  /// Runs [read] with a spinner; the answer is dropped when the person has moved on.
  Future<void> _run(Future<RecipeDraft> Function(Map<String, String> names, KnownProducts known) read, _Mode input) async {
    final request = ++_request;
    bool stale() => !mounted || request != _request;
    setState(() {
      _loading = true;
      _error = null;
      _offerText = false;
    });
    try {
      final seed = await ref.read(baseSeedProvider.future);
      final names = {for (final e in seed.ingredients.entries) e.key: e.value.name};
      if (stale()) return;
      final draft = await read(names, seed.known);
      if (stale()) return;
      _show(draft, input);
    } on RecipeImportException catch (e) {
      if (stale()) return;
      setState(() {
        _loading = false;
        _error = e.message;
        _offerText = true;
      });
    } on Object {
      if (stale()) return;
      setState(() {
        _loading = false;
        _error = SCommon.somethingWrong;
      });
    }
  }

  void _parseLink() {
    final value = _link.text.trim();
    if (value.isEmpty || _loading) return;
    final social = socialVideoUrl(value);
    if (social != null) {
      _openForm(RecipeDraft.video(social, id: _newId()), _Mode.link);
      return;
    }
    _run(
      (names, known) async => RecipeDraft.fromPage(
        await ref.read(recipeImporterProvider).import(value, names),
        names,
        id: _newId(),
        known: known,
      ),
      _Mode.link,
    );
  }

  void _parseText() {
    final value = _text.text;
    final trimmed = value.trim();
    if (trimmed.isEmpty || _loading) return;
    if (extractWebUrl(trimmed) == trimmed) {
      _link.text = trimmed;
      _go(_Mode.link);
      return;
    }
    // The video link is kept apart: it must not become the title or a step.
    final video = socialVideoUrl(value);
    final body = video == null ? value : value.replaceAll(video, ' ');
    _run(
      (names, known) async => RecipeDraft.fromText(
        parseRecipeText(body, names),
        names,
        id: _newId(),
        rawText: value,
        video: video,
        known: known,
      ),
      _Mode.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final parent = _parent;
    // The form asks about its own changes and then calls _back itself.
    final inForm = _mode == _Mode.form;
    return PopScope(
      canPop: inForm || (parent == null && !_dirty),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !inForm) _back();
      },
      child: KeyedSubtree(
        key: ValueKey(_mode),
        child: switch (_mode) {
          _Mode.choose => _choose(),
          _Mode.link => _linkPage(),
          _Mode.text => _textPage(),
          _Mode.preview => RecipePreview(
              draft: _parsed!,
              onEdit: () => _openForm(_parsed, _Mode.preview),
            ),
          _Mode.form => OwnRecipeForm(
              key: ValueKey(_formDraft?.id),
              draft: _formDraft,
              draftIsBaseline: _formReturn == _Mode.preview,
              onClose: _back,
            ),
        },
      ),
    );
  }

  Widget _page({required List<Widget> children, Widget? bottomBar}) => OPage(
        title: SR1.addRecipe,
        showBack: _parent != null ? true : null,
        bottomBar: bottomBar,
        children: children,
      );

  Widget _choose() => _page(
        children: [
          _Choice(
            key: const ValueKey('choose_link'),
            icon: Icons.link_rounded,
            title: SS7.chooseLink,
            note: SS7.chooseLinkNote,
            onTap: () => _go(_Mode.link),
          ),
          const SizedBox(height: Gap.md),
          _Choice(
            key: const ValueKey('choose_text'),
            icon: Icons.notes_rounded,
            title: SS7.chooseText,
            note: SS7.chooseTextNote,
            onTap: () => _go(_Mode.text),
          ),
          const SizedBox(height: Gap.md),
          _Choice(
            key: const ValueKey('choose_manual'),
            icon: Icons.edit_rounded,
            title: SS7.chooseManual,
            note: SS7.chooseManualNote,
            onTap: () => _openForm(null, _Mode.choose),
          ),
        ],
      );

  Widget _pasteButton(TextEditingController controller) => Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: () => _paste(controller),
          icon: const Icon(Icons.content_paste_rounded),
          label: const Text(SS7.pasteClipboard),
        ),
      );

  List<Widget> _errorBlock() => [
        if (_error != null) ...[
          const SizedBox(height: Gap.md),
          Semantics(
            liveRegion: true,
            child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        ],
        if (_offerText)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => _go(_Mode.text),
              child: const Text(SS7.pasteTextInstead),
            ),
          ),
      ];

  Widget _linkPage() => _page(
        bottomBar: DraftBar(
          primaryLabel: SS7.parse,
          busy: _loading,
          onPrimary: _link.text.trim().isEmpty ? null : _parseLink,
        ),
        children: [
          TextField(
            key: const ValueKey('link_field'),
            controller: _link,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.go,
            autocorrect: false,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _parseLink(),
            decoration: const InputDecoration(labelText: SS7.linkLabel, hintText: SS7.linkHint),
          ),
          const SizedBox(height: Gap.sm),
          _pasteButton(_link),
          ..._errorBlock(),
          const SizedBox(height: Gap.xl),
          Text(SS7.videoNote, style: Theme.of(context).textTheme.bodyMedium),
        ],
      );

  Widget _textPage() => _page(
        bottomBar: DraftBar(
          primaryLabel: SS7.parse,
          busy: _loading,
          onPrimary: _text.text.trim().isEmpty ? null : _parseText,
        ),
        children: [
          TextField(
            key: const ValueKey('recipe_text_field'),
            controller: _text,
            minLines: 8,
            maxLines: 16,
            maxLength: _maxText,
            keyboardType: TextInputType.multiline,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: SS7.textLabel, alignLabelWithHint: true),
          ),
          const SizedBox(height: Gap.sm),
          _pasteButton(_text),
          ..._errorBlock(),
        ],
      );
}

/// One big row of the first page.
class _Choice extends StatelessWidget {
  const _Choice({super.key, required this.icon, required this.title, required this.note, required this.onTap});

  final IconData icon;
  final String title;
  final String note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return OCard(
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, color: theme.colorScheme.primary),
          const SizedBox(width: Gap.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: Gap.xs),
                Text(note, style: theme.textTheme.bodyMedium!.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
