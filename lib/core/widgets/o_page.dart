import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../theme/app_text.dart';
import '../theme/tokens.dart';

/// The frame of a screen: a large title that shrinks into a pinned header while
/// scrolling, content in a centred column. The large title shares one row with
/// the back button and the actions when it fits there on one line.
class OPage extends StatelessWidget {
  const OPage({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.showBack,
    required List<Widget> this.children,
    this.bottomBar,
    this.floatingActionButton,
    this.onRefresh,
  }) : slivers = null;

  /// For long lists: the content is given as slivers.
  const OPage.slivers({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.showBack,
    required List<Widget> this.slivers,
    this.bottomBar,
    this.floatingActionButton,
    this.onRefresh,
  }) : children = null;

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  /// Null shows the button when there is a screen to go back to.
  final bool? showBack;
  final List<Widget>? children;
  final List<Widget>? slivers;
  final Widget? bottomBar;
  final Widget? floatingActionButton;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    // Asks about this page's own route: a sheet or a dialog above it is not a way back.
    final back = showBack ?? (ModalRoute.of(context)?.canPop ?? false);
    final media = MediaQuery.of(context);

    return Scaffold(
      bottomNavigationBar: bottomBar,
      floatingActionButton: floatingActionButton,
      body: _ActionsWidth(
          builder: (actionsWidth, onActionsWidth) => LayoutBuilder(builder: (context, box) {
        final width = box.maxWidth - media.padding.horizontal;
        final side = math.max(Gap.screen(width), (width - Gap.contentMaxWidth) / 2);
        final left = side + media.padding.left;
        final right = side + media.padding.right;
        final header = _Header.measure(
          context,
          title: title,
          subtitle: subtitle,
          actions: actions,
          back: back,
          left: left,
          right: right,
          width: box.maxWidth,
          actionsWidth: actionsWidth ?? actions.length * Gap.minTouch,
          onActionsWidth: onActionsWidth,
        );

        Widget scroll = CustomScrollView(
          physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPersistentHeader(pinned: true, delegate: header),
            SliverPadding(
              padding: EdgeInsets.only(
                left: left,
                right: right,
                top: Gap.sm,
                bottom: Gap.x2 +
                    (bottomBar == null ? media.padding.bottom : 0) +
                    (floatingActionButton == null ? 0 : Gap.x4 + Gap.x2),
              ),
              sliver: children != null
                  ? SliverList.list(children: children!)
                  : SliverMainAxisGroup(slivers: slivers!),
            ),
          ],
        );
        if (onRefresh != null) {
          scroll = RefreshIndicator(
            onRefresh: onRefresh!,
            edgeOffset: header.minExtent,
            child: scroll,
          );
        }
        return scroll;
      })),
    );
  }
}

/// Keeps the laid out width of the actions: the header needs it before layout
/// to know whether the title fits next to them.
class _ActionsWidth extends StatefulWidget {
  const _ActionsWidth({required this.builder});

  final Widget Function(double? width, ValueChanged<double> onWidth) builder;

  @override
  State<_ActionsWidth> createState() => _ActionsWidthState();
}

class _ActionsWidthState extends State<_ActionsWidth> {
  double? _width;

  void _onWidth(double width) {
    if (mounted && width != _width) setState(() => _width = width);
  }

  @override
  Widget build(BuildContext context) => widget.builder(_width, _onWidth);
}

/// Reports the width of its child after the frame in which it changed.
class _WidthReporter extends SingleChildRenderObjectWidget {
  const _WidthReporter({required this.onWidth, required super.child});

  final ValueChanged<double> onWidth;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderWidthReporter(onWidth);

  @override
  void updateRenderObject(BuildContext context, _RenderWidthReporter renderObject) =>
      renderObject.onWidth = onWidth;
}

class _RenderWidthReporter extends RenderProxyBox {
  _RenderWidthReporter(this.onWidth);

  ValueChanged<double> onWidth;
  double? _reported;

  @override
  void performLayout() {
    super.performLayout();
    final width = size.width;
    if (width == _reported) return;
    _reported = width;
    WidgetsBinding.instance.addPostFrameCallback((_) => onWidth(width));
  }
}

class _Header extends SliverPersistentHeaderDelegate {
  _Header({
    required this.title,
    required this.subtitle,
    required this.actions,
    required this.back,
    required this.left,
    required this.right,
    required this.topInset,
    required this.barHeight,
    required this.blockHeight,
    required this.inline,
    required this.rowHeight,
    required this.onActionsWidth,
    required this.titleStyle,
    required this.collapsedStyle,
    required this.subtitleStyle,
    required this.background,
    required this.below,
    required this.textHeight,
    required this.actionsWidth,
  });

  /// Measures the large title with the current text size so that nothing is cut.
  factory _Header.measure(
    BuildContext context, {
    required String title,
    required String? subtitle,
    required List<Widget> actions,
    required bool back,
    required double left,
    required double right,
    required double width,
    required double actionsWidth,
    required ValueChanged<double> onActionsWidth,
  }) {
    final theme = Theme.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final display = AppText.of(context);
    final base = DefaultTextStyle.of(context).style;
    final subtitleStyle = theme.textTheme.bodyMedium!
        .copyWith(color: theme.colorScheme.onSurfaceVariant);
    final available = math.max(0.0, width - left - right);

    double measure(String text, TextStyle style, {double maxWidth = double.infinity, bool h = false}) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: base.merge(style)),
        textDirection: direction,
        textScaler: scaler,
      )..layout(maxWidth: maxWidth);
      final result = h ? painter.height : painter.width;
      painter.dispose();
      return result;
    }

    // A word wider than the screen would be broken in the middle: make the
    // whole title a little smaller instead.
    var titleStyle = display.screenTitle;
    var longest = 0.0;
    for (final word in title.split(RegExp(r'\s+'))) {
      longest = math.max(longest, measure(word, titleStyle));
    }
    if (longest > available && longest > 0) {
      titleStyle = titleStyle.copyWith(
          fontSize: titleStyle.fontSize! * (available / longest) * 0.98);
    }

    // Room left for the title between the back button and the actions.
    var beside = available;
    if (back) beside -= Gap.minTouch + Gap.xs - Gap.md;
    if (actions.isNotEmpty) beside -= actionsWidth - Gap.md + Gap.sm;

    final titleHeight = measure(title, titleStyle, maxWidth: available, h: true);
    final oneLine = measure(title, titleStyle) <= available;
    // With nothing beside it, a title of one line still sits in the same place.
    final inline = !back && actions.isEmpty
        ? oneLine
        : measure(title, titleStyle) <= beside;

    final subtitleHeight = subtitle == null
        ? 0.0
        : measure(subtitle, subtitleStyle, maxWidth: available, h: true);
    // `below`: the title does not fit beside the actions, so the actions row goes under the text.
    final below = !inline && actions.isNotEmpty && !back;
    var block = inline ? 0.0 : titleHeight;
    if (subtitle != null) block += (inline ? 0 : Gap.xs) + subtitleHeight;
    final textBlock = block;
    if (below) block += Gap.sm + Gap.minTouch;
    final collapsed = display.screenTitleCollapsed;
    final barScale = math.min(scaler.scale(collapsed.fontSize!) / collapsed.fontSize!, 1.3);

    final barHeight =
        math.max(56.0, collapsed.fontSize! * collapsed.height! * barScale + Gap.lg);

    return _Header(
      title: title,
      subtitle: subtitle,
      actions: actions,
      back: back,
      left: left,
      right: right,
      topInset: MediaQuery.paddingOf(context).top,
      barHeight: barHeight,
      blockHeight: block == 0 ? 0 : block.ceilToDouble() + 1,
      inline: inline,
      rowHeight: inline ? math.max(barHeight, titleHeight.ceilToDouble() + 1) : barHeight,
      onActionsWidth: onActionsWidth,
      titleStyle: titleStyle,
      collapsedStyle: collapsed,
      subtitleStyle: subtitleStyle,
      background: theme.scaffoldBackgroundColor,
      below: below,
      textHeight: textBlock.ceilToDouble() + 1,
      actionsWidth: actionsWidth,
    );
  }

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final bool back;
  final double left;
  final double right;
  final double topInset;
  final double barHeight;
  final double blockHeight;

  /// The large title is in the row of the back button and the actions.
  final bool inline;
  final double rowHeight;
  final ValueChanged<double> onActionsWidth;
  final TextStyle titleStyle;
  final TextStyle collapsedStyle;
  final TextStyle subtitleStyle;
  final Color background;

  /// The actions sit under the title and subtitle (expanded) and move up into the bar
  /// on scroll. The bar then keeps the small title and reserves [actionsWidth].
  final bool below;

  /// Height of the title with the subtitle, used only when [below].
  final double textHeight;

  /// Laid out width of the actions, reserved in the bar when [below].
  final double actionsWidth;

  bool get _hasBar => back || actions.isNotEmpty;

  /// Where the block under the row starts, under the top inset: the large title
  /// with the subtitle, or the subtitle alone when the title is [inline].
  double get _blockTop => inline ? rowHeight : (below ? Gap.lg : (_hasBar ? barHeight : Gap.lg));

  /// Top of the actions row when expanded, under the top inset.
  double get _actionsTop => _blockTop + textHeight + Gap.sm;

  @override
  double get minExtent => topInset + barHeight;

  @override
  double get maxExtent =>
      topInset +
      math.max(_blockTop + blockHeight + Gap.sm, barHeight + (inline ? Gap.sm : Gap.x2));

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final range = maxExtent - minExtent;
    final t = (shrinkOffset / range).clamp(0.0, 1.0);
    // The small title appears in the second half of the way.
    final small = ((t - 0.5) * 2).clamp(0.0, 1.0);
    // An inline title stays in the bar, so the bar always hides the subtitle.
    // In `below` the bar stays clear while the large title is up, so it does not cover it.
    final barAlpha = below ? small : (_hasBar || inline ? 1.0 : (shrinkOffset / Gap.sm).clamp(0.0, 1.0));
    final largeAlpha = (1 - t * (inline ? 2 : 1.5)).clamp(0.0, 1.0);

    Widget largeTitle() => Semantics(header: true, child: Text(title, style: titleStyle));
    Widget smallTitle() => Opacity(
          opacity: small,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Semantics(
              header: true,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: collapsedStyle,
              ),
            ),
          ),
        );

    return ClipRect(
      child: ColoredBox(
        color: background,
        child: Stack(
          children: [
            Positioned(
              left: left,
              right: right,
              top: topInset + _blockTop - shrinkOffset,
              child: ExcludeSemantics(
                excluding: small > 0,
                child: Opacity(
                  opacity: (1 - t * 1.5).clamp(0.0, 1.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!inline) largeTitle(),
                      if (subtitle != null) ...[
                        if (!inline) const SizedBox(height: Gap.xs),
                        Text(subtitle!, style: subtitleStyle),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: topInset + math.max(barHeight, rowHeight - shrinkOffset),
              child: ColoredBox(
                color: background.withValues(alpha: barAlpha),
                child: Padding(
                  padding: EdgeInsets.only(
                    top: topInset,
                    // The back arrow and the actions line up with the content.
                    left: back ? left - Gap.md : left,
                    right: actions.isEmpty ? right : right - Gap.md,
                  ),
                  child: Row(
                    children: [
                      if (back) ...[
                        IconButton(
                          onPressed: () => Navigator.maybePop(context),
                          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                          icon: const Icon(Icons.arrow_back_rounded),
                        ),
                        const SizedBox(width: Gap.xs),
                      ],
                      Expanded(
                        child: inline
                            ? Stack(
                                alignment: AlignmentDirectional.centerStart,
                                children: [
                                  ExcludeSemantics(
                                    excluding: small > 0,
                                    child: Opacity(opacity: largeAlpha, child: largeTitle()),
                                  ),
                                  if (small > 0) smallTitle(),
                                ],
                              )
                            : small == 0
                                ? const SizedBox()
                                : smallTitle(),
                      ),
                      if (actions.isNotEmpty && !below)
                        _WidthReporter(
                          onWidth: onActionsWidth,
                          child: Row(mainAxisSize: MainAxisSize.min, children: actions),
                        ),
                      if (below) SizedBox(width: actionsWidth),
                    ],
                  ),
                ),
              ),
            ),
            if (below)
              Positioned(
                left: left,
                right: right - Gap.md,
                top: topInset + math.max((barHeight - Gap.minTouch) / 2, _actionsTop - shrinkOffset),
                height: Gap.minTouch,
                child: Align(
                  alignment: Alignment(-1 + 2 * t, 0),
                  child: _WidthReporter(
                    onWidth: onActionsWidth,
                    child: Row(mainAxisSize: MainAxisSize.min, children: actions),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_Header old) => true;
}
