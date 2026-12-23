import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/data/auth_providers.dart';
import '../../auth/presentation/account_screen.dart';

/// The account of a signed-in person, opened from the profile.
class AccountPage extends ConsumerWidget {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(authUserProvider, (previous, next) {
      if (previous?.value == null || !next.hasValue || next.value != null) return;
      final route = ModalRoute.of(context);
      if (route == null || !route.isActive) return;
      // Signed out: there is nothing to show here any more.
      route.isCurrent ? Navigator.of(context).pop() : Navigator.of(context).removeRoute(route);
    });
    return const OPage(title: S.account, children: [AccountSection()]);
  }
}
