import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/s_b5.dart';
import '../../../core/l10n/s_s8.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/widgets.dart';
import '../../family_group/data/group_providers.dart';
import '../../family_group/domain/family_group.dart';
import '../../family_group/domain/group_repository.dart';
import '../data/auth_providers.dart';
import '../domain/auth.dart';
import 'auth_screens.dart';

/// First letter of the name for the round avatar ("?" when there is none).
String avatarLetter(AuthUser? user) {
  final name = user?.shownName.trim() ?? '';
  return name.isEmpty ? '?' : name.characters.first.toUpperCase();
}

/// The person's card at the top of the profile: a round avatar, the name and
/// what they signed in with. A guest gets a short note and the sign-in button.
class AccountCard extends ConsumerWidget {
  const AccountCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authUserProvider).value;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final muted = text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant);
    final name = user == null ? S.accountGuest : (user.shownName.isEmpty ? S.account : user.shownName);
    final ink = scheme.onPrimaryContainer;

    return OCard(
      padding: const EdgeInsets.all(Gap.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Semantics(
                label: name,
                image: true,
                child: CircleAvatar(
                  radius: 32,
                  backgroundColor: scheme.primaryContainer,
                  child: user == null
                      ? ExcludeSemantics(child: Icon(Icons.person_rounded, size: 32, color: ink))
                      : ExcludeSemantics(
                          child: Text(
                            avatarLetter(user),
                            textScaler: TextScaler.noScaling,
                            style: text.headlineSmall?.copyWith(color: ink),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: Gap.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: text.titleLarge),
                    if (user?.email != null)
                      Text(user!.email!, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted),
                    if (user != null && user.usesGoogle)
                      const Padding(
                        padding: EdgeInsets.only(top: Gap.sm),
                        child: StatusBadge(S.signedInWithGoogle, tone: BadgeTone.green),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (user == null) ...[
            const SizedBox(height: Gap.lg),
            Text(SS8.guestHint, style: muted),
            const SizedBox(height: Gap.lg),
            FilledButton(
              onPressed: () => context.push('/auth/sign-in'),
              child: const Text(S.signInOrUp, textAlign: TextAlign.center),
            ),
          ],
        ],
      ),
    );
  }
}

/// Runs an account action and shows its problem (or [done]) as a message.
Future<void> _guarded(BuildContext context, Future<void> Function() action, {String? done}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    if (done != null) messenger.showSnackBar(SnackBar(content: Text(done)));
  } on AuthException catch (e) {
    final m = authMessage(e.problem);
    if (m != null) messenger.showSnackBar(SnackBar(content: Text(m)));
  }
}

/// The account part of the profile page: the card and, when signed in, the
/// e-mail confirmation note and the sign-out button. Deleting the account is
/// not here (it frightens people): see [DeleteAccountButton] in the settings.
class AccountSection extends ConsumerWidget {
  const AccountSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authUserProvider).value;
    final repo = ref.read(authRepositoryProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AccountCard(),
        // A guest sees one button (in the card): the sign-in screen links to sign-up.
        if (user != null) ...[
          if (!user.emailVerified && !user.usesGoogle && user.email != null) ...[
            const SizedBox(height: Gap.md),
            OCard(
              variant: OCardVariant.sunken,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(S.verifyEmail),
                  TextButton(
                    onPressed: () => _guarded(context, repo.sendEmailVerification, done: S.verificationSent),
                    child: const Text(S.resendVerify),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: Gap.md),
          FilledButton.tonalIcon(
            icon: const Icon(Icons.logout_rounded, size: 20),
            label: const Text(S.signOut),
            onPressed: () => _guarded(context, repo.signOut),
          ),
        ],
      ],
    );
  }
}

/// "Delete account", a quiet text button for the very bottom of the settings.
/// Shown only to a signed-in person; asks for confirmation first.
class DeleteAccountButton extends ConsumerWidget {
  const DeleteAccountButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authUserProvider).value;
    if (user == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final role = ref.watch(myGroupProvider).value?.group.roleOf(user.uid);
    final groupNote = switch (role) {
      null => null,
      GroupRole.owner => S.deleteGroupOwnerNote,
      _ => S.deleteGroupMemberNote,
    };

    Future<void> confirm() async {
      // Read the repositories before the first await.
      final groups = ref.read(familyGroupRepositoryProvider);
      final auth = ref.read(authRepositoryProvider);
      final messenger = ScaffoldMessenger.of(context);
      final yes = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          scrollable: true,
          icon: Icon(Icons.delete_forever_rounded, color: scheme.error),
          title: const Text(S.deleteConfirmTitle),
          content: Text(groupNote == null ? S.deleteConfirmBody : '${S.deleteConfirmBody}\n\n$groupNote'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(S.cancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text(S.deleteAccount),
            ),
          ],
        ),
      );
      if (yes != true || !context.mounted) return;

      // E-mail accounts confirm the password first; Google accounts sign in again.
      String? password;
      if (!user.usesGoogle) {
        password = await showDialog<String>(
          context: context,
          builder: (_) => const _ReauthDialog(),
        );
        if (password == null || password.isEmpty || !context.mounted) return;
      }

      final typed = password;
      await _guarded(context, () async {
        await auth.reauthenticate(password: typed);
        // Group data before the account: once the sign-in is gone, Firestore refuses us.
        try {
          await groups.deleteMyData(user.uid);
        } on GroupUnavailableException {
          messenger.showSnackBar(const SnackBar(content: Text(S.groupErrorUnavailable)));
          return;
        } on GroupRuleException {
          messenger.showSnackBar(const SnackBar(content: Text(S.groupErrorRule)));
          return;
        } catch (_) {
          messenger.showSnackBar(const SnackBar(content: Text(S.groupErrorUnavailable)));
          return;
        }
        await auth.deleteAccount();
      });
    }

    return Center(
      child: TextButton(
        style: TextButton.styleFrom(foregroundColor: scheme.error, minimumSize: const Size(48, 48)),
        onPressed: confirm,
        child: const Text(S.deleteAccount),
      ),
    );
  }
}

/// Asks for the password again. Returns the typed text, or null on cancel.
class _ReauthDialog extends StatefulWidget {
  const _ReauthDialog();

  @override
  State<_ReauthDialog> createState() => _ReauthDialogState();
}

class _ReauthDialogState extends State<_ReauthDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      scrollable: true,
      icon: Icon(Icons.lock_rounded, color: scheme.error),
      title: const Text(SB5.reauthTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(SB5.reauthBody),
          const SizedBox(height: Gap.md),
          TextField(
            key: const ValueKey('reauth_password'),
            controller: _controller,
            obscureText: true,
            autofocus: true,
            enableSuggestions: false,
            autocorrect: false,
            decoration: const InputDecoration(labelText: S.passwordLabel),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(S.cancel),
        ),
        FilledButton(
          key: const ValueKey('reauth_confirm'),
          style: FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError),
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text(S.deleteAccount),
        ),
      ],
    );
  }
}
