import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/s_s8.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/widgets.dart';
import '../data/auth_providers.dart';
import '../domain/auth.dart';
import '../domain/auth_validation.dart';

/// Text for a problem; null when nothing should be shown (user cancelled).
String? authMessage(AuthProblem p) => switch (p) {
      AuthProblem.invalidEmail => S.authInvalidEmail,
      AuthProblem.weakPassword => S.authWeakPassword,
      AuthProblem.passwordsDiffer => S.authPasswordsDiffer,
      AuthProblem.emailInUse => S.authEmailInUse,
      AuthProblem.wrongCredentials => S.authWrongCredentials,
      AuthProblem.userDisabled => S.authUserDisabled,
      AuthProblem.tooManyRequests => S.authTooMany,
      AuthProblem.network => S.authNetwork,
      AuthProblem.cancelled => null,
      AuthProblem.unavailable => S.authUnavailable,
      AuthProblem.requiresRecentLogin => S.authRecentLogin,
      AuthProblem.unknown => S.authUnknown,
    };

/// Back to where the person came from, or to the home screen.
void leaveAuth(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go('/today');
  }
}

/// Shared page frame: the title and one column of fields and buttons.
class _AuthPage extends StatelessWidget {
  const _AuthPage({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return OPage(
      title: title,
      children: [
        // One child, so that no field is thrown away while scrolling.
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ],
    );
  }
}

/// The one main button of a screen; a spinner inside while the work runs.
class _MainButton extends StatelessWidget {
  const _MainButton({required this.label, required this.busy, required this.onPressed});

  final String label;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
        onPressed: busy ? null : onPressed,
        child: busy
            ? const SizedBox.square(
                dimension: Gap.xl,
                child: CircularProgressIndicator(strokeWidth: 2, semanticsLabel: SCommon.loading),
              )
            : Text(label, textAlign: TextAlign.center),
      );
}

/// A tinted block with a message.
class _Notice extends StatelessWidget {
  const _Notice(this.message, {required this.icon, required this.background, required this.ink});

  final String message;
  final IconData icon;
  final Color background;
  final Color ink;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        container: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(Radii.card),
          ),
          child: Padding(
            padding: const EdgeInsets.all(Gap.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 20, color: ink),
                const SizedBox(width: Gap.md),
                Expanded(
                  child: Text(message, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: ink)),
                ),
              ],
            ),
          ),
        ),
      );
}

class _PasswordField extends StatefulWidget {
  const _PasswordField({
    required this.controller,
    required this.label,
    this.error,
    this.autofillHint = AutofillHints.password,
    this.action = TextInputAction.done,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String? error;
  final String autofillHint;
  final TextInputAction action;
  final VoidCallback? onSubmitted;

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      obscureText: _hidden,
      enableSuggestions: false,
      autocorrect: false,
      maxLength: 128,
      textInputAction: widget.action,
      autofillHints: [widget.autofillHint],
      onSubmitted: (_) => widget.onSubmitted?.call(),
      decoration: InputDecoration(
        labelText: widget.label,
        errorText: widget.error,
        counterText: '',
        suffixIcon: IconButton(
          tooltip: _hidden ? SS8.showPassword : SS8.hidePassword,
          icon: Icon(_hidden ? Icons.visibility_rounded : Icons.visibility_off_rounded),
          onPressed: () => setState(() => _hidden = !_hidden),
        ),
      ),
    );
  }
}

TextField _emailField(TextEditingController c, String? error, {VoidCallback? onSubmitted}) => TextField(
      controller: c,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      autofillHints: const [AutofillHints.email],
      autocorrect: false,
      maxLength: 254,
      onSubmitted: (_) => onSubmitted?.call(),
      decoration: InputDecoration(
        labelText: S.emailLabel,
        errorText: error,
        counterText: '',
      ),
    );

/// State shared by the three screens: busy flag, message, repository.
mixin _AuthFormState<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  bool busy = false;
  String? message;

  AuthRepository get repo => ref.read(authRepositoryProvider);

  /// Runs [action]; shows its problem as [message]; true when it worked.
  Future<bool> run(Future<void> Function() action) async {
    setState(() {
      busy = true;
      message = null;
    });
    var ok = false;
    try {
      await action();
      ok = true;
    } on AuthException catch (e) {
      message = authMessage(e.problem);
    }
    if (mounted) setState(() => busy = false);
    return ok;
  }

  Future<void> google() async {
    if (await run(repo.signInWithGoogle) && mounted) leaveAuth(context);
  }

  Widget unavailableBanner(BuildContext context) => repo.isAvailable
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: Gap.md),
          child: _Notice(
            S.authUnavailable,
            icon: Icons.warning_amber_rounded,
            background: AppColors.of(context).warnContainer,
            ink: AppColors.of(context).onWarnContainer,
          ),
        );

  Widget messageText(BuildContext context) => message == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: Gap.md),
          child: _Notice(
            message!,
            icon: Icons.error_outline_rounded,
            background: Theme.of(context).colorScheme.errorContainer,
            ink: Theme.of(context).colorScheme.onErrorContainer,
          ),
        );

  Widget googleButton() => FilledButton.tonalIcon(
        icon: const Icon(Icons.account_circle_rounded, size: 20),
        label: const Text(S.continueGoogle, textAlign: TextAlign.center),
        onPressed: busy || !repo.isAvailable ? null : google,
      );
}

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> with _AuthFormState {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _emailError;
  String? _passwordError;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final e = emailProblem(_email.text);
    setState(() {
      _emailError = e == null ? null : authMessage(e);
      _passwordError = _password.text.isEmpty ? S.enterPassword : null;
    });
    if (_emailError != null || _passwordError != null) return;
    final ok = await run(() => repo.signIn(email: _email.text, password: _password.text));
    if (ok && mounted) leaveAuth(context);
  }

  @override
  Widget build(BuildContext context) {
    return _AuthPage(
      title: S.signInTitle,
      children: [
        unavailableBanner(context),
        _emailField(_email, _emailError),
        const SizedBox(height: Gap.md),
        _PasswordField(
          controller: _password,
          label: S.passwordLabel,
          error: _passwordError,
          onSubmitted: _submit,
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => context.push('/auth/reset'),
            child: const Text(S.forgotPassword),
          ),
        ),
        _MainButton(
          label: S.signInButton,
          busy: busy,
          onPressed: repo.isAvailable ? _submit : null,
        ),
        messageText(context),
        const SizedBox(height: Gap.lg),
        const Center(child: Text(S.orWord)),
        const SizedBox(height: Gap.lg),
        googleButton(),
        const SizedBox(height: Gap.sm),
        TextButton(
          onPressed: () => context.pushReplacement('/auth/sign-up'),
          child: const Text(S.noAccount),
        ),
        TextButton(onPressed: () => leaveAuth(context), child: const Text(S.continueGuest)),
      ],
    );
  }
}

class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> with _AuthFormState {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _again = TextEditingController();
  String? _emailError;
  String? _passwordError;
  String? _againError;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final e = emailProblem(_email.text);
    final p = passwordProblem(_password.text);
    final c = confirmProblem(_password.text, _again.text);
    setState(() {
      _emailError = e == null ? null : authMessage(e);
      _passwordError = p == null ? null : authMessage(p);
      _againError = (p == null && c != null) ? authMessage(c) : null;
    });
    if (_emailError != null || _passwordError != null || _againError != null) return;
    final ok = await run(
      () => repo.signUp(email: _email.text, password: _password.text, name: _name.text),
    );
    if (ok && mounted) leaveAuth(context);
  }

  @override
  Widget build(BuildContext context) {
    return _AuthPage(
      title: S.signUpTitle,
      children: [
        unavailableBanner(context),
        TextField(
          controller: _name,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.givenName],
          maxLength: 30,
          decoration: const InputDecoration(
            labelText: SS8.nameOptional,
            counterText: '',
          ),
        ),
        const SizedBox(height: Gap.md),
        _emailField(_email, _emailError),
        const SizedBox(height: Gap.md),
        _PasswordField(
          controller: _password,
          label: S.passwordLabel,
          error: _passwordError,
          autofillHint: AutofillHints.newPassword,
          action: TextInputAction.next,
        ),
        // The error under the field says the same, so never both.
        if (_passwordError == null)
          Padding(
            padding: const EdgeInsets.only(top: Gap.xs, bottom: Gap.sm),
            child: Text(S.passwordRules, style: Theme.of(context).textTheme.bodySmall),
          )
        else
          const SizedBox(height: Gap.md),
        _PasswordField(
          controller: _again,
          label: S.passwordAgain,
          error: _againError,
          autofillHint: AutofillHints.newPassword,
          onSubmitted: _submit,
        ),
        const SizedBox(height: Gap.lg),
        _MainButton(
          label: S.signUpButton,
          busy: busy,
          onPressed: repo.isAvailable ? _submit : null,
        ),
        messageText(context),
        const SizedBox(height: Gap.lg),
        const Center(child: Text(S.orWord)),
        const SizedBox(height: Gap.lg),
        googleButton(),
        const SizedBox(height: Gap.sm),
        TextButton(
          onPressed: () => context.pushReplacement('/auth/sign-in'),
          child: const Text(S.haveAccount),
        ),
      ],
    );
  }
}

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> with _AuthFormState {
  final _email = TextEditingController();
  String? _emailError;
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final e = emailProblem(_email.text);
    setState(() => _emailError = e == null ? null : authMessage(e));
    if (_emailError != null) return;
    // The same answer whether or not the address has an account.
    final ok = await run(() async {
      try {
        await repo.sendPasswordReset(_email.text);
      } on AuthException catch (e) {
        if (e.problem != AuthProblem.wrongCredentials) rethrow;
      }
    });
    if (ok && mounted) setState(() => _sent = true);
  }

  @override
  Widget build(BuildContext context) {
    return _AuthPage(
      title: S.resetTitle,
      children: [
        unavailableBanner(context),
        _emailField(_email, _emailError, onSubmitted: _submit),
        const SizedBox(height: Gap.lg),
        _MainButton(
          label: S.resetSend,
          busy: busy,
          onPressed: repo.isAvailable ? _submit : null,
        ),
        messageText(context),
        if (_sent)
          Padding(
            padding: const EdgeInsets.only(top: Gap.lg),
            child: _Notice(
              S.resetSent,
              icon: Icons.mark_email_read_rounded,
              background: Theme.of(context).colorScheme.primaryContainer,
              ink: Theme.of(context).colorScheme.onPrimaryContainer,
            ),
          ),
      ],
    );
  }
}
