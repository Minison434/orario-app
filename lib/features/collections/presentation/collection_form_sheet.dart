import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s10.dart';
import '../../../core/storage/safe_prefs.dart';
import '../../../core/widgets/widgets.dart';
import '../data/collections_provider.dart';
import '../domain/recipe_collection.dart';
import 'collection_look.dart';

/// Opens the sheet that makes a collection, or changes [existing].
/// Returns the collection id, or null when the sheet was closed.
Future<String?> showCollectionForm(
  BuildContext context, {
  RecipeCollection? existing,
}) =>
    showOSheetBuilder<String>(
      context,
      (_) => _CollectionForm(existing: existing),
    );

class _CollectionForm extends ConsumerStatefulWidget {
  const _CollectionForm({this.existing});

  final RecipeCollection? existing;

  @override
  ConsumerState<_CollectionForm> createState() => _CollectionFormState();
}

class _CollectionFormState extends ConsumerState<_CollectionForm> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late int _color = widget.existing?.color ?? defaultCollectionColor;
  late String _icon = widget.existing?.icon ?? defaultCollectionIcon;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final notifier = ref.read(collectionsProvider.notifier);
    final existing = widget.existing;
    try {
      String? id;
      CollectionError? error;
      if (existing == null) {
        final made =
            await notifier.create(_name.text, color: _color, icon: _icon);
        id = made.id;
        error = made.error;
      } else {
        id = existing.id;
        error = await notifier.rename(existing.id, _name.text);
        error ??= await notifier.changeLook(
          existing.id,
          color: _color,
          icon: _icon,
        );
      }
      if (!mounted) return;
      if (error == null) {
        Navigator.of(context).pop(id);
        return;
      }
      setState(() {
        _saving = false;
        _error = SS10.error(error!);
      });
    } on StorageWriteException {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = SS10.saveFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final editing = widget.existing != null;

    ButtonStyle choiceStyle(Color background, bool selected) =>
        IconButton.styleFrom(
          backgroundColor: background,
          foregroundColor: scheme.onSurface,
          minimumSize: const Size.square(Gap.minTouch),
          side: selected
              ? BorderSide(color: scheme.primary, width: Gap.xs / 2)
              : BorderSide(color: AppColors.of(context).hairline),
        );

    return OSheet(
      title: editing ? SS10.renameTitle : SS10.newCollection,
      actionBar: ActionBar(
        primaryLabel: editing ? SS10.save : SS10.create,
        onPrimary: _saving ? null : _submit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: SS10.nameLabel,
              errorText: _error,
              errorMaxLines: 3,
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: Gap.lg),
          Text(SS10.colorLabel, style: theme.textTheme.titleSmall),
          const SizedBox(height: Gap.sm),
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              for (var i = 0; i < collectionSwatchCount; i++)
                IconButton(
                  tooltip: SS10.colorNames[i],
                  isSelected: _color % collectionSwatchCount == i,
                  style: choiceStyle(
                    collectionColor(i, theme.brightness),
                    _color % collectionSwatchCount == i,
                  ),
                  icon: const SizedBox.square(dimension: Gap.x2),
                  selectedIcon: const Icon(Icons.check_rounded),
                  onPressed: () => setState(() => _color = i),
                ),
            ],
          ),
          const SizedBox(height: Gap.lg),
          Text(SS10.iconLabel, style: theme.textTheme.titleSmall),
          const SizedBox(height: Gap.sm),
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              for (final key in collectionIconKeys)
                IconButton(
                  tooltip: SS10.iconName(key),
                  isSelected: _icon == key,
                  style: choiceStyle(
                    _icon == key
                        ? scheme.secondaryContainer
                        : AppColors.of(context).sunken,
                    _icon == key,
                  ),
                  icon: Icon(collectionIcon(key)),
                  onPressed: () => setState(() => _icon = key),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
