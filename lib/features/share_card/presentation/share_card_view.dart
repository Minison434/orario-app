import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/l10n/s_s11.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/price_tag.dart';
import '../../recipes/domain/recipe.dart';
import '../../recipes/presentation/cover/dish_cover.dart';
import '../domain/share_card_data.dart';

/// Logical size of the picture. At pixel ratio 3 it is exactly 1080x1350 (feed)
/// and 1080x1920 (story).
enum ShareCardFormat {
  feed(360, 450),
  story(360, 640);

  const ShareCardFormat(this.width, this.height);

  final double width;
  final double height;

  Size get size => Size(width, height);
}

/// The cover is always exactly this top part of the picture.
const _coverShare = 0.55;

/// The photo the card may show: only the person's own photo of an own recipe.
/// Bundled photos belong to other people and are never put on the card.
ImageProvider? shareCardPhoto(Recipe recipe) {
  final path = recipe.photoPath;
  if (!recipe.isOwn || path == null) return null;
  return ResizeImage(FileImage(File(path)), width: 1080);
}

/// The picture that is shared. It looks the same on every phone: it has its own
/// theme and media data and takes nothing from the app around it.
class ShareCardView extends StatelessWidget {
  const ShareCardView({
    super.key,
    required this.recipe,
    required this.data,
    required this.format,
    required this.showPrice,
  });

  final Recipe recipe;
  final ShareCardData data;
  final ShareCardFormat format;
  final bool showPrice;

  @override
  Widget build(BuildContext context) {
    final theme = AppTheme.light();
    return SizedBox.fromSize(
      size: format.size,
      child: MediaQuery(
        data: MediaQueryData(
          size: format.size,
          textScaler: TextScaler.noScaling,
          disableAnimations: true,
        ),
        child: Theme(
          data: theme,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: IconTheme(
              data: theme.iconTheme,
              child: DefaultTextHeightBehavior(
                textHeightBehavior: const TextHeightBehavior(),
                child: Builder(builder: _card),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(BuildContext context) {
    final theme = Theme.of(context);
    final base = theme.textTheme.bodyMedium!;
    return ColoredBox(
      color: theme.colorScheme.surface,
      child: DefaultTextStyle(
        style: base,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: format.height * _coverShare, child: _cover()),
            Expanded(child: _info(context)),
          ],
        ),
      ),
    );
  }

  Widget _cover() {
    final photo = shareCardPhoto(recipe);
    if (photo == null) return DishCover(recipe: recipe);
    return Image(
      image: photo,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => DishCover(recipe: recipe),
    );
  }

  /// The text under the cover. The gaps between the blocks are equal, at most
  /// [Gap.xl], and give way when the text is long.
  Widget _info(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final story = format == ShareCardFormat.story;
    final muted = theme.textTheme.bodyMedium!.copyWith(color: scheme.onSurfaceVariant);
    final price = showPrice ? data.priceText : null;
    const gap = Flexible(child: SizedBox(height: Gap.xl));

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: Gap.x2, vertical: story ? Gap.lg : Gap.sm),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title(context),
          const SizedBox(height: Gap.xs),
          Text(
            data.meta.join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: muted.copyWith(fontSize: story ? 16 : 13),
          ),
          if (price != null) ...[gap, _price(context, price, muted)],
          gap,
          _products(context),
          const SizedBox(height: Gap.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  data.moreText ?? '',
                  maxLines: 1,
                  style: muted.copyWith(fontSize: story ? 15 : 13),
                ),
              ),
              Text(
                SS11.brand,
                style: AppText.of(context)
                    .stepNumber
                    .copyWith(color: scheme.primary, fontSize: story ? 16 : 12),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// The price tag with its source: side by side in the feed, one under the
  /// other in the story.
  Widget _price(BuildContext context, String price, TextStyle muted) {
    final theme = Theme.of(context);
    final story = format == ShareCardFormat.story;
    final text = theme.textTheme;
    final tag = Theme(
      data: theme.copyWith(
        textTheme: text.copyWith(
          titleSmall: text.titleSmall!.copyWith(fontSize: story ? 19 : 14),
        ),
      ),
      child: PriceTag.text(price),
    );
    final note = data.priceNote == null
        ? null
        : Text(
            // Beside the tag there is room for two lines: the month starts its own.
            story ? data.priceNote! : _twoLines(data.priceNote!),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: muted.copyWith(fontSize: story ? 13 : 11, height: 1.25),
          );

    if (story) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          tag,
          if (note != null) ...[const SizedBox(height: Gap.xs), note],
        ],
      );
    }
    return Row(
      children: [
        tag,
        if (note != null) ...[const SizedBox(width: Gap.md), Expanded(child: note)],
      ],
    );
  }

  /// Breaks the price note before its month, after the last comma.
  static String _twoLines(String note) {
    final at = note.lastIndexOf(', ');
    return at < 0 ? note : '${note.substring(0, at + 1)}\n${note.substring(at + 2)}';
  }

  /// The largest size at which the name fits in its number of lines; the last
  /// one takes up to three lines and cuts the rest.
  Widget _title(BuildContext context) {
    // (font size, lines), from the best to the smallest.
    final steps = format == ShareCardFormat.story
        ? const [(32.0, 1), (30.0, 1), (28.0, 2), (25.0, 2), (22.0, 2), (20.0, 3)]
        : const [(24.0, 1), (22.0, 1), (21.0, 2), (19.0, 2), (17.0, 2), (15.0, 3)];
    final base = DefaultTextStyle.of(context).style.merge(
          Theme.of(context).textTheme.headlineSmall!.copyWith(fontWeight: FontWeight.w800, height: 1.15),
        );

    return LayoutBuilder(builder: (context, box) {
      var (size, lines) = steps.last;
      for (final (s, n) in steps) {
        final painter = TextPainter(
          text: TextSpan(text: data.title, style: base.copyWith(fontSize: s)),
          textDirection: TextDirection.ltr,
          maxLines: n,
        )..layout(maxWidth: box.maxWidth);
        final fits = !painter.didExceedMaxLines;
        painter.dispose();
        if (fits) {
          (size, lines) = (s, n);
          break;
        }
      }
      return Text(
        data.title,
        maxLines: lines,
        overflow: TextOverflow.ellipsis,
        style: base.copyWith(fontSize: size),
      );
    });
  }

  /// Two columns, filled row by row. The border between them moves and the
  /// letters get a little smaller, so that names are cut as rarely as possible.
  Widget _products(BuildContext context) {
    final story = format == ShareCardFormat.story;
    final base = DefaultTextStyle.of(context)
        .style
        .merge(Theme.of(context).textTheme.bodyMedium!.copyWith(height: story ? 1.35 : 1.25));
    final sizes = story ? const [15.0, 14.0, 13.0, 12.0] : const [13.0, 12.5, 12.0];
    final names = data.ingredients;
    final left = [for (var i = 0; i < names.length; i += 2) names[i]];
    final right = [for (var i = 1; i < names.length; i += 2) names[i]];

    return LayoutBuilder(builder: (context, box) {
      double widest(List<String> column, TextStyle style) {
        var width = 0.0;
        for (final name in column) {
          final painter = TextPainter(
            text: TextSpan(text: name, style: style),
            textDirection: TextDirection.ltr,
            maxLines: 1,
          )..layout();
          width = math.max(width, painter.width.ceilToDouble() + 1);
          painter.dispose();
        }
        return width;
      }

      final room = box.maxWidth - Gap.md;
      var style = base.copyWith(fontSize: sizes.last);
      var leftWidth = room / 2;
      for (final size in sizes) {
        final candidate = base.copyWith(fontSize: size);
        final a = widest(left, candidate);
        final b = widest(right, candidate);
        if (a + b <= room) {
          style = candidate;
          leftWidth = (room / 2).clamp(a, room - b);
          break;
        }
      }

      Widget column(List<String> column) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final name in column)
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
            ],
          );

      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: leftWidth, child: column(left)),
          const SizedBox(width: Gap.md),
          Expanded(child: column(right)),
        ],
      );
    });
  }
}
