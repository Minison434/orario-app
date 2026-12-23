import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_r1.dart';
import '../../../core/l10n/s_s11.dart';
import '../../../core/platform/image_sharer.dart';
import '../../../core/widgets/widgets.dart';
import '../../recipes/data/seed_repository.dart';
import '../../recipes/domain/recipe.dart';
import '../data/share_card_providers.dart';
import '../domain/share_card_data.dart';
import 'share_card_view.dart';

/// The preview may take this part of the screen height, so that the controls
/// under it stay visible.
const _previewHeightShare = 0.55;

/// A picture of a recipe to share or keep. [portions] is optional.
class ShareCardScreen extends ConsumerStatefulWidget {
  const ShareCardScreen({super.key, required this.recipeId, this.portions});

  final String recipeId;
  final int? portions;

  @override
  ConsumerState<ShareCardScreen> createState() => _ShareCardScreenState();
}

class _ShareCardScreenState extends ConsumerState<ShareCardScreen> {
  final _boundaryKey = GlobalKey();
  ShareCardFormat _format = ShareCardFormat.feed;
  bool _showPrice = true;
  bool _busy = false;

  Future<Uint8List> _capture() async {
    final boundary = _boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 3);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  Future<void> _export(Recipe recipe, {required bool save}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final failed = save ? SS11.notSaved : SS11.notShared;
    void say(String message) {
      if (mounted) messenger.showSnackBar(SnackBar(content: Text(message)));
    }

    try {
      final photo = shareCardPhoto(recipe);
      if (photo != null) await precacheImage(photo, context, onError: (_, _) {});
      // The photo and the disabled buttons are painted before the picture is taken.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final name = 'orario_${recipe.id}_${_format.name}';
      final png = await _capture();
      if (!mounted) return;
      final sharer = ref.read(imageSharerProvider);
      final ok = save ? await sharer.save(png, name: name) : await sharer.share(png, name: name);
      if (!ok) {
        say(failed);
      } else if (save) {
        say(SS11.saved);
      }
    } catch (_) {
      say(failed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final seed = ref.watch(seedDataProvider);
    final data = seed.value;

    if (data == null) {
      return OPage(
        title: SR1.shareCard,
        children: [
          if (seed.hasError)
            ErrorState(onRetry: () => ref.invalidate(seedDataProvider))
          else
            // A still skeleton: the router test settles every frame while the
            // data is loading, and an endless pulse would never let it.
            MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: const Skeleton(height: 360, radius: Radii.card),
            ),
        ],
      );
    }

    final recipe = data.recipesById[widget.recipeId];
    if (recipe == null) {
      return const OPage(title: SR1.shareCard, children: [EmptyState(title: SS11.notFound)]);
    }

    final asked = widget.portions;
    final portions = asked == null || asked <= 0 ? recipe.servings : asked;
    final cost = ref.watch(costCalculatorProvider)?.dishCost(
          recipe,
          portions: portions,
          cityId: ref.watch(selectedCityProvider).id,
        );
    final card = buildShareCardData(
      recipe: recipe,
      portions: portions,
      catalog: data.ingredients,
      cost: cost,
    );
    final hasPrice = card.priceText != null;
    final canSave = ref.watch(canSaveImageProvider).value ?? false;

    return OPage(
      title: SR1.shareCard,
      bottomBar: ActionBar(
        primaryLabel: SS11.share,
        onPrimary: _busy ? null : () => _export(recipe, save: false),
        secondaryLabel: canSave ? SS11.save : null,
        onSecondary: _busy ? null : () => _export(recipe, save: true),
      ),
      // One child: the picture is never unloaded by scrolling.
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _preview(recipe, card),
            const SizedBox(height: Gap.lg),
            SegmentedButton<ShareCardFormat>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: ShareCardFormat.feed,
                  label: Text(SS11.feed, key: ValueKey('share_card_feed'), textAlign: TextAlign.center),
                ),
                ButtonSegment(
                  value: ShareCardFormat.story,
                  label: Text(SS11.story, key: ValueKey('share_card_story'), textAlign: TextAlign.center),
                ),
              ],
              selected: {_format},
              onSelectionChanged: (v) => setState(() => _format = v.first),
            ),
            const SizedBox(height: Gap.sm),
            SwitchListTile(
              key: const ValueKey('share_card_price'),
              contentPadding: EdgeInsets.zero,
              title: const Text(SS11.showPrice),
              subtitle: hasPrice ? null : const Text(SS11.noPrice),
              value: hasPrice && _showPrice,
              onChanged: hasPrice ? (v) => setState(() => _showPrice = v) : null,
            ),
          ],
        ),
      ],
    );
  }

  Widget _preview(Recipe recipe, ShareCardData card) {
    final maxHeight = MediaQuery.sizeOf(context).height * _previewHeightShare;
    return LayoutBuilder(builder: (context, box) {
      final scale = math.min(box.maxWidth / _format.width, maxHeight / _format.height);
      return Center(
        child: Semantics(
          label: SS11.preview,
          image: true,
          child: ExcludeSemantics(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(Radii.card),
                boxShadow: Shadows.e2(Theme.of(context).brightness),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(Radii.card),
                child: SizedBox(
                  width: _format.width * scale,
                  height: _format.height * scale,
                  child: FittedBox(
                    child: RepaintBoundary(
                      key: _boundaryKey,
                      child: ShareCardView(
                        recipe: recipe,
                        data: card,
                        format: _format,
                        showPrice: _showPrice,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    });
  }
}
