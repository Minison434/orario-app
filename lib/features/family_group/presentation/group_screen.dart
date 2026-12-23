import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/s_s9a.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/data/auth_providers.dart';
import '../../planner/domain/meal_plan.dart';
import '../../profile/presentation/settings_row.dart';
import '../data/copy_plan.dart';
import '../data/data_scope.dart';
import '../data/group_providers.dart';
import '../domain/family_group.dart';
import '../domain/group_repository.dart';

String roleName(GroupRole role) => switch (role) {
      GroupRole.owner => S.roleOwner,
      GroupRole.member => S.roleMember,
      GroupRole.guest => S.roleGuest,
      GroupRole.child => S.roleChild,
    };

String roleHint(GroupRole role) => switch (role) {
      GroupRole.owner => S.roleOwnerHint,
      GroupRole.member => S.roleMemberHint,
      GroupRole.guest => S.roleGuestHint,
      GroupRole.child => S.roleChildHint,
    };

/// The owner first, then the others in the order they came (the storage
/// returns members sorted by id, which says nothing to a person).
List<GroupMember> membersOwnerFirst(List<GroupMember> members) => [
      ...members.where((m) => m.role == GroupRole.owner),
      ...members.where((m) => m.role != GroupRole.owner),
    ];

/// What a member is called in the list: their own name if they set one,
/// "Ви" for the viewer, otherwise "Учасник N" ([nextNumber] is called only then).
String memberTitle(GroupMember m, String viewerId, int Function() nextNumber) {
  final name = m.name;
  if (m.userId == viewerId) return name == null ? S.groupYou : '$name (${S.groupYou})';
  return name ?? S.groupMemberN(nextNumber());
}

/// Roles that can be given by an invitation (never the owner).
const _invitableRoles = [GroupRole.member, GroupRole.child, GroupRole.guest];

/// Owns its controller, so it is disposed only after the closing animation.
class _MyNameDialog extends StatefulWidget {
  const _MyNameDialog({required this.initial});
  final String initial;

  @override
  State<_MyNameDialog> createState() => _MyNameDialogState();
}

class _MyNameDialogState extends State<_MyNameDialog> {
  late final TextEditingController _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(S.groupMyName),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: maxMemberNameLength,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(helperText: S.groupMyNameHelp, helperMaxLines: 3),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text(S.groupCancel)),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text(S.groupMyNameSave),
        ),
      ],
    );
  }
}

class GroupScreen extends ConsumerStatefulWidget {
  const GroupScreen({super.key});

  @override
  ConsumerState<GroupScreen> createState() => _GroupScreenState();
}

class _GroupScreenState extends ConsumerState<GroupScreen> {
  final _code = TextEditingController();
  GroupRole _inviteRole = GroupRole.member;
  String? _lastCode;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _say(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Runs a repository action and turns known failures into a short message.
  Future<void> _run(Future<void> Function() action, {String? ruleMessage}) async {
    try {
      await action();
    } on GroupUnavailableException {
      if (mounted) _say(S.groupErrorUnavailable);
    } on GroupRuleException {
      if (mounted) _say(ruleMessage ?? S.groupErrorRule);
    } on StateError {
      if (mounted) _say(ruleMessage ?? S.groupErrorRule);
    }
  }

  /// Creates the group; when the personal plan has dishes, asks whether to
  /// start the shared plan with them (the personal plan stays on the phone).
  Future<void> _create(String uid) async {
    final repo = ref.read(familyGroupRepositoryProvider);
    final factory = ref.read(groupDataFactoryProvider);
    final mine = factory == null ? <PlanEntry>[] : await shareableLocalPlan();
    var copy = false;
    if (mine.isNotEmpty) {
      if (!mounted) return;
      final answer = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text(S.groupCopyPlanTitle),
          content: const Text(S.groupCopyPlanBody),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text(S.groupCopyPlanNo)),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text(S.groupCopyPlanYes)),
          ],
        ),
      );
      if (answer == null) return; // closed without choosing: do nothing
      copy = answer;
    }
    await _run(() async {
      final view = await repo.createGroup(uid);
      if (copy && factory != null) {
        try {
          await factory.plan(view.id).save(mine);
        } catch (_) {
          if (mounted) _say(S.groupErrorUnavailable);
        }
      }
    });
  }

  Future<void> _editMyName(String uid, String? current) async {
    final saved = await showDialog<String>(
      context: context,
      builder: (_) => _MyNameDialog(initial: current ?? ''),
    );
    if (saved == null) return;
    await _run(() => ref.read(familyGroupRepositoryProvider).setMyName(uid, saved));
  }

  Future<bool> _confirm(String question) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(question),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text(S.groupCancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text(S.groupConfirm)),
        ],
      ),
    );
    return ok ?? false;
  }

  /// The title and one block under it (built in full, not lazily).
  Widget _page(Widget body) => OPage(title: S.groupTitle, children: [body]);

  Widget get _loading => _page(const Column(
        children: [
          Skeleton(height: 72, radius: Radii.card),
          SizedBox(height: Gap.md),
          Skeleton(height: 72, radius: Radii.card),
        ],
      ));

  @override
  Widget build(BuildContext context) {
    // Without the cloud nothing can be shared: no forms that would pretend to.
    if (ref.watch(groupDataFactoryProvider) == null) {
      return _page(const EmptyState(icon: Icons.groups_rounded, title: SS9a.groupSoon));
    }
    final auth = ref.watch(authUserProvider);
    if (auth.isLoading && !auth.hasValue) return _loading;
    final user = auth.value;
    if (user == null) {
      return _page(EmptyState(
        icon: Icons.groups_rounded,
        title: S.groupSubtitle,
        message: S.groupNeedAccount,
        actionLabel: S.signInOrUp,
        onAction: () => context.push('/auth/sign-in'),
      ));
    }
    final group = ref.watch(myGroupProvider);
    final view = group.value;
    if (view == null) {
      if (group.hasError) {
        return _page(ErrorState(
          message: S.groupErrorUnavailable,
          onRetry: () => ref.invalidate(myGroupProvider),
        ));
      }
      if (group.isLoading) return _loading;
      return _page(_noGroup(context, user.uid));
    }
    return _page(_inGroup(context, user.uid, view));
  }

  Widget _noGroup(BuildContext context, String uid) {
    final repo = ref.read(familyGroupRepositoryProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(S.groupNone),
        const SizedBox(height: Gap.lg),
        FilledButton.icon(
          onPressed: () => _create(uid),
          icon: const Icon(Icons.group_add_rounded),
          label: const Text(S.groupCreate, textAlign: TextAlign.center),
        ),
        const SizedBox(height: Gap.x2),
        const SectionHeader(S.groupJoinTitle),
        const SizedBox(height: Gap.sm),
        TextField(
          controller: _code,
          autocorrect: false,
          enableSuggestions: false,
          inputFormatters: [LengthLimitingTextInputFormatter(64)],
          decoration: const InputDecoration(labelText: S.groupCodeLabel),
        ),
        const SizedBox(height: Gap.sm),
        OutlinedButton(
          onPressed: () {
            final code = _code.text.trim();
            if (code.isEmpty) return;
            _run(() => repo.acceptInvitation(uid, code), ruleMessage: S.groupErrorCode);
          },
          child: const Text(S.groupJoin, textAlign: TextAlign.center),
        ),
      ],
    );
  }

  Widget _memberRow(GroupView view, String uid, GroupMember m, String title) {
    final repo = ref.read(familyGroupRepositoryProvider);
    final isOwner = view.group.canDo(uid, GroupAction.invite);
    return SettingsRow(
      title: title,
      value: roleName(m.role),
      trailing: m.userId == uid
          ? IconButton(
              tooltip: S.groupMyNameSet,
              icon: const Icon(Icons.edit_rounded),
              onPressed: () => _editMyName(uid, m.name),
            )
          : isOwner && m.role != GroupRole.owner
              ? PopupMenuButton<String>(
                  tooltip: S.groupChangeRole,
                  icon: const Icon(Icons.more_vert_rounded),
                  onSelected: (v) async {
                    if (v == 'remove') {
                      if (await _confirm(S.groupRemoveAsk)) {
                        await _run(() => repo.removeMember(uid, m.userId));
                      }
                    } else {
                      final role = GroupRole.values.byName(v);
                      await _run(() => repo.changeRole(uid, m.userId, role));
                    }
                  },
                  itemBuilder: (_) => [
                    for (final r in _invitableRoles)
                      if (r != m.role) PopupMenuItem(value: r.name, child: Text(roleName(r))),
                    const PopupMenuItem(value: 'remove', child: Text(S.groupRemove)),
                  ],
                )
              // Keeps the roles in one column.
              : const SizedBox(width: kMinInteractiveDimension),
    );
  }

  Widget _inGroup(BuildContext context, String uid, GroupView view) {
    final repo = ref.read(familyGroupRepositoryProvider);
    final text = Theme.of(context).textTheme;
    final group = view.group;
    final isOwner = group.canDo(uid, GroupAction.invite);
    var n = 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(S.groupMembers),
        for (final m in membersOwnerFirst(group.members))
          _memberRow(view, uid, m, memberTitle(m, uid, () => ++n)),
        if (isOwner) ...[
          const SizedBox(height: Gap.xl),
          const SectionHeader(S.groupInviteTitle),
          ChipRow<GroupRole>(
            items: [for (final r in _invitableRoles) ChipItem(value: r, label: roleName(r))],
            selected: {_inviteRole},
            onTap: (r) => setState(() => _inviteRole = r),
          ),
          const SizedBox(height: Gap.xs),
          Text(roleHint(_inviteRole), style: text.bodySmall),
          const SizedBox(height: Gap.md),
          FilledButton.icon(
            onPressed: () => _run(() async {
              final inv = await repo.invite(uid, _inviteRole);
              if (mounted) setState(() => _lastCode = inv.id);
            }),
            icon: const Icon(Icons.person_add_rounded),
            label: const Text(S.groupInviteButton, textAlign: TextAlign.center),
          ),
          if (_lastCode != null) ...[
            const SizedBox(height: Gap.lg),
            Text(S.groupInviteCode, style: text.labelMedium),
            Row(
              children: [
                Expanded(child: SelectableText(_lastCode!, style: text.titleMedium)),
                IconButton(
                  tooltip: S.groupCopy,
                  icon: const Icon(Icons.copy_rounded),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: _lastCode!));
                    if (mounted) _say(S.groupCopied);
                  },
                ),
              ],
            ),
            Text(S.groupInviteShare, style: text.bodySmall),
          ],
          if (view.pendingInvitations.isNotEmpty) ...[
            const SizedBox(height: Gap.xl),
            const SectionHeader(S.groupPending),
            for (final inv in view.pendingInvitations)
              SettingsRow(
                title: roleName(inv.role),
                trailing: TextButton(
                  onPressed: () => _run(() async {
                    await repo.revokeInvitation(uid, inv.id);
                    if (mounted && _lastCode == inv.id) setState(() => _lastCode = null);
                  }),
                  child: const Text(S.groupRevoke),
                ),
              ),
          ],
        ],
        const SizedBox(height: Gap.x2),
        if (isOwner)
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            onPressed: () async {
              if (await _confirm(S.groupDeleteAsk)) {
                _lastCode = null;
                await _run(() => repo.deleteGroup(uid));
              }
            },
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text(S.groupDelete),
          )
        else
          TextButton.icon(
            onPressed: () async {
              if (await _confirm(S.groupLeaveAsk)) {
                await _run(() => repo.removeMember(uid, uid));
              }
            },
            icon: const Icon(Icons.logout_rounded),
            label: const Text(S.groupLeave),
          ),
      ],
    );
  }
}
