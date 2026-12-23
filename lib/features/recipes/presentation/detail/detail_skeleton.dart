import 'package:flutter/material.dart';

import '../../../../core/widgets/widgets.dart';

/// The shape of the recipe page while the data loads.
class DetailSkeleton extends StatelessWidget {
  const DetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
        label: SCommon.loading,
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Gap.contentMaxWidth),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AspectRatio(aspectRatio: 4 / 3, child: Skeleton(height: double.infinity, radius: 0)),
                  Padding(
                    padding: EdgeInsets.all(Gap.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Skeleton(height: 32),
                        SizedBox(height: Gap.lg),
                        Skeleton(height: 96),
                        SizedBox(height: Gap.lg),
                        Skeleton(height: 56),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
