import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/l10n/s_s3.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../collections/data/collections_provider.dart';

/// One row that leads to the collections; nothing when there are none.
class CollectionStrip extends ConsumerWidget {
  const CollectionStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collections = ref.watch(collectionsProvider).value;
    if (collections == null || collections.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Gap.md),
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: () => context.push('/collections'),
            borderRadius: BorderRadius.circular(Radii.field),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Gap.minTouch),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      SS3.collections(collections.length),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
