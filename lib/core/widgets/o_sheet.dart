import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'action_bar.dart';

/// Body of a bottom sheet: a title, a scrollable content and a bar that stays
/// above the keyboard. The drag handle comes from the theme.
class OSheet extends StatelessWidget {
  const OSheet({super.key, required this.title, required this.child, this.actionBar});

  final String title;
  final Widget child;
  final ActionBar? actionBar;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.md),
              child: Semantics(
                header: true,
                child: Text(title, style: Theme.of(context).textTheme.titleLarge),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
                child: actionBar == null ? SafeArea(top: false, child: child) : child,
              ),
            ),
            ?actionBar,
          ],
        ),
      );
}

/// Opens an [OSheet] as a modal bottom sheet.
Future<T?> showOSheet<T>(
  BuildContext context, {
  required String title,
  required Widget child,
  ActionBar? actionBar,
  bool useRootNavigator = false,
}) =>
    showOSheetBuilder<T>(
      context,
      (_) => OSheet(title: title, actionBar: actionBar, child: child),
      useRootNavigator: useRootNavigator,
    );

/// The same sheet for content with its own state: [builder] returns a widget
/// that builds an [OSheet].
Future<T?> showOSheetBuilder<T>(
  BuildContext context,
  WidgetBuilder builder, {
  bool useRootNavigator = false,
}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      useRootNavigator: useRootNavigator,
      constraints: const BoxConstraints(maxWidth: Gap.contentMaxWidth),
      builder: builder,
    );
