import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_state.dart';
import '../../core/network/api_exception.dart';
import '../../theme/vestry_theme.dart';

class AppLaunchPage extends ConsumerWidget {
  const AppLaunchPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(appSessionProvider)
      .when(
        loading: () => const _LaunchState(
          message: 'Checking parish session…',
          loading: true,
        ),
        data: (_) => const _LaunchState(
          message: 'Opening your parish workspace…',
          loading: true,
        ),
        error: (error, stackTrace) => _LaunchState(
          message: error is ApiException ? error.message : 'Could not connect to Vestry. Check your connection and try again.',
          onRetry: () => ref.invalidate(appSessionProvider),
        ),
      );
}

class _LaunchState extends StatelessWidget {
  const _LaunchState({
    required this.message,
    this.loading = false,
    this.onRetry,
  });

  final String message;
  final bool loading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: VestryColors.forest,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.account_balance_rounded,
                color: Colors.white,
                size: 32,
              ),
            ),
            const SizedBox(height: 15),
            const Text(
              'Vestry',
              style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 9),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: VestryColors.muted, fontSize: 12),
            ),
            if (loading) ...[
              const SizedBox(height: 20),
              const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ] else if (onRetry != null) ...[
              const SizedBox(height: 16),
              FilledButton(onPressed: onRetry, child: const Text('Try again')),
            ],
          ],
        ),
      ),
    ),
  );
}

class SignInPage extends ConsumerStatefulWidget {
  const SignInPage({super.key});

  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

class SessionExpiredPage extends StatelessWidget {
  const SessionExpiredPage({super.key});

  @override
  Widget build(BuildContext context) => _AuthScaffold(
    title: 'Your session expired',
    subtitle: 'Sign in again to continue working with your parish.',
    children: [
      const _AuthMessage(
        text: 'Your session is no longer active. Sign in again to continue.',
      ),
      const SizedBox(height: 16),
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: () => context.go('/sign-in'),
          child: const Text('Return to sign in'),
        ),
      ),
    ],
  );
}

class OAuthCallbackPage extends StatelessWidget {
  const OAuthCallbackPage({super.key});

  @override
  Widget build(BuildContext context) => _AuthScaffold(
    title: 'Sign-in return',
    subtitle: 'Vestry opened the authentication return link.',
    children: [
      const _AuthMessage(
        text: 'Google and Facebook sign-in cannot establish the app’s secure session yet. Complete sign-in with your parish email and password while the mobile session handoff is being implemented.',
      ),
      const SizedBox(height: 16),
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: () => context.go('/sign-in'),
          child: const Text('Continue to sign in'),
        ),
      ),
    ],
  );
}

class _SignInPageState extends ConsumerState<SignInPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _showPassword = false;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _AuthScaffold(
    title: 'Welcome back',
    subtitle: 'Sign in to your parish workspace.',
    children: [
      Form(
        key: _formKey,
        child: Column(
          children: [
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [
                AutofillHints.username,
                AutofillHints.email,
              ],
              decoration: const InputDecoration(
                labelText: 'Email address',
                prefixIcon: Icon(Icons.mail_outline_rounded),
              ),
              validator: (value) => value == null || !value.contains('@')
                  ? 'Enter a valid email address.'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _password,
              obscureText: !_showPassword,
              autofillHints: const [AutofillHints.password],
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  tooltip: _showPassword ? 'Hide password' : 'Show password',
                  onPressed: () =>
                      setState(() => _showPassword = !_showPassword),
                  icon: Icon(
                    _showPassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                ),
              ),
              validator: (value) => value == null || value.isEmpty
                  ? 'Enter your password.'
                  : null,
            ),
            if (_message != null) ...[
              const SizedBox(height: 12),
              _AuthMessage(text: _message!),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox.square(
                        dimension: 19,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Sign in'),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Center(
        child: TextButton.icon(
          onPressed: () => _showInvitationHelp(context),
          icon: const Icon(Icons.mail_outline_rounded, size: 17),
          label: const Text('I have an invitation'),
        ),
      ),
      const Text(
        'Google and Facebook sign-in will be enabled after a secure mobile session handoff is available.',
        textAlign: TextAlign.center,
        style: TextStyle(color: VestryColors.muted, fontSize: 11),
      ),
    ],
  );

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await ref
          .read(apiClientProvider)
          .postJson(
            '/auth/login',
            data: {'email': _email.text.trim(), 'password': _password.text},
            allowUnauthenticated: true,
          );
      final session = await bootstrapAppSession(ref);
      if (!mounted) return;
      if (session.isSignedIn) {
        context.go('/app');
      } else {
        setState(
          () => _message = 'The server did not establish an active session. Please try again.',
        );
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _message = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'Could not sign in. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showInvitationHelp(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Open your invitation'),
      content: const Text(
        'Open the invitation link sent by your parish on this device. The app will validate the token before accepting it.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

class ParishSetupPage extends ConsumerStatefulWidget {
  const ParishSetupPage({super.key});

  @override
  ConsumerState<ParishSetupPage> createState() => _ParishSetupPageState();
}

class _ParishSetupPageState extends ConsumerState<ParishSetupPage> {
  final _formKey = GlobalKey<FormState>();
  final _parish = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _showPassword = false;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _parish.dispose();
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _AuthScaffold(
    title: 'Set up your parish',
    subtitle:
        'Create a secure workspace for parish finances and administration.',
    children: [
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: VestryColors.mint,
          borderRadius: BorderRadius.circular(15),
        ),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.verified_user_outlined,
              color: VestryColors.forest,
              size: 20,
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'The person who creates the parish workspace becomes its first Chairman.',
                style: TextStyle(
                  color: VestryColors.forestDark,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 17),
      const _AuthMessage(
        text: 'This permanently creates the parish and makes you its first Chairman. The app checks availability again before sending the request.',
      ),
      const SizedBox(height: 17),
      Form(
        key: _formKey,
        child: Column(
          children: [
            _field(_parish, 'Parish name', Icons.church_outlined),
            const SizedBox(height: 11),
            _field(_name, 'Your full name', Icons.person_outline_rounded),
            const SizedBox(height: 11),
            _field(
              _email,
              'Email address',
              Icons.mail_outline_rounded,
              email: true,
            ),
            const SizedBox(height: 11),
            _field(
              _password,
              'Password',
              Icons.lock_outline_rounded,
              password: true,
            ),
            const SizedBox(height: 7),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Use 12 to 128 characters.',
                style: TextStyle(color: VestryColors.muted, fontSize: 11),
              ),
            ),
            const SizedBox(height: 11),
            TextFormField(
              controller: _confirm,
              obscureText: !_showPassword,
              decoration: const InputDecoration(
                labelText: 'Confirm password',
                prefixIcon: Icon(Icons.lock_outline_rounded),
              ),
              validator: (value) =>
                  value != _password.text ? 'Passwords do not match.' : null,
            ),
            if (_message != null) ...[
              const SizedBox(height: 12),
              _AuthMessage(text: _message!, error: true),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : _submitSetup,
                child: _busy
                    ? const SizedBox.square(
                        dimension: 19,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Create parish workspace'),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Center(
        child: TextButton(
          onPressed: () => context.go('/sign-in'),
          child: const Text('Already have an account? Sign in'),
        ),
      ),
    ],
  );

  Future<void> _submitSetup() async {
    if (!_formKey.currentState!.validate()) return;
    if (_password.text != _confirm.text) {
      setState(() => _message = 'Passwords do not match.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create this parish permanently?'),
        content: Text(
          'Create “${_parish.text.trim()}” and make ${_name.text.trim()} its first Chairman? This one-time action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Review details'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Create parish'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final api = ref.read(vestryApiProvider);
      // Setup is one-time. Recheck immediately before the only mutation.
      final status = await api.getSetupStatus();
      if (status is! Map || status['setupRequired'] != true) {
        ref.invalidate(appSessionProvider);
        if (mounted) {
          setState(
            () => _message = 'Parish setup has already been claimed. Sign in with the existing parish account.',
          );
          context.go('/sign-in');
        }
        return;
      }
      await api.createParish(
        parishName: _parish.text.trim(),
        name: _name.text.trim(),
        email: _email.text.trim(),
        password: _password.text,
      );
      final session = await bootstrapAppSession(ref);
      if (!mounted) return;
      if (session.isSignedIn) {
        context.go('/app');
      } else {
        context.go('/sign-in');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Parish created. Sign in with your new account.'),
          ),
        );
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 409 &&
          (error.code == 'SETUP_ALREADY_CLAIMED' || error.code == null)) {
        ref.invalidate(appSessionProvider);
        context.go('/sign-in');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Parish setup was claimed before your request. Sign in with the existing parish account.',
            ),
          ),
        );
      } else {
        setState(() => _message = error.message);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'Could not create the parish. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool email = false,
    bool password = false,
  }) => TextFormField(
    controller: controller,
    keyboardType: email ? TextInputType.emailAddress : TextInputType.text,
    obscureText: password && !_showPassword,
    decoration: InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      suffixIcon: password
          ? IconButton(
              tooltip: _showPassword ? 'Hide password' : 'Show password',
              onPressed: () => setState(() => _showPassword = !_showPassword),
              icon: Icon(
                _showPassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
            )
          : null,
    ),
    validator: (value) {
      if (value == null || value.trim().isEmpty) {
        return 'This field is required.';
      }
      if (email && !value.contains('@')) {
        return 'Enter a valid email address.';
      }
      if (password && (value.length < 12 || value.length > 128)) {
        return 'Use 12 to 128 characters.';
      }
      return null;
    },
  );
}

class InvitationPage extends ConsumerStatefulWidget {
  const InvitationPage({required this.token, super.key});
  final String token;

  @override
  ConsumerState<InvitationPage> createState() => _InvitationPageState();
}

class _InvitationPageState extends ConsumerState<InvitationPage> {
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _existingAccount = false;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _name.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _AuthScaffold(
    title: 'Parish invitation',
    subtitle: 'Complete your account setup to join your parish.',
    children: [
      _AuthMessage(
        text: widget.token.isEmpty
            ? 'This invitation link is missing its token. Open the full link from your parish invitation email.'
            : 'Invitation links expire after 7 days and can be accepted once.',
      ),
      if (!_existingAccount) ...[
        const SizedBox(height: 16),
        TextField(
          controller: _name,
          decoration: const InputDecoration(
            labelText: 'Full name',
            prefixIcon: Icon(Icons.person_outline_rounded),
          ),
        ),
        const SizedBox(height: 11),
        TextField(
          controller: _password,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Create password (12–128 characters)',
            prefixIcon: Icon(Icons.lock_outline_rounded),
          ),
        ),
        const SizedBox(height: 11),
        TextField(
          controller: _confirm,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Confirm password',
            prefixIcon: Icon(Icons.lock_outline_rounded),
          ),
        ),
      ] else ...[
        const SizedBox(height: 16),
        const _AuthMessage(
          text: 'Accepting as an existing parish account. The invitation token will be sent without account details.',
        ),
      ],
      const SizedBox(height: 18),
      if (_message != null) ...[
        _AuthMessage(text: _message!, error: true),
        const SizedBox(height: 12),
      ],
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: widget.token.isEmpty || _busy ? null : _accept,
          child: _busy
              ? const SizedBox.square(
                  dimension: 19,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Accept invitation'),
        ),
      ),
      const SizedBox(height: 10),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          onPressed: _busy
              ? null
              : () => setState(() {
                  _existingAccount = !_existingAccount;
                  _message = null;
                }),
          child: Text(
            _existingAccount
                ? 'Create a new parish account'
                : 'I already have a parish account',
          ),
        ),
      ),
    ],
  );

  Future<void> _accept() async {
    if (!_existingAccount &&
        (_name.text.trim().isEmpty ||
            _password.text.length < 12 ||
            _password.text.length > 128 ||
            _confirm.text != _password.text)) {
      setState(
        () => _message = 'Enter your name and a matching password with 12 to 128 characters.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final payload = <String, Object?>{'token': widget.token};
      if (!_existingAccount) {
        payload['name'] = _name.text.trim();
        payload['password'] = _password.text;
      }
      await ref
          .read(apiClientProvider)
          .postJson(
            '/invitations/accept',
            data: payload,
            allowUnauthenticated: true,
          );
      final session = await bootstrapAppSession(ref);
      if (!mounted) return;
      if (session.isSignedIn) {
        context.go('/app');
      } else {
        context.go('/sign-in');
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _message = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'Could not accept the invitation. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

class _AuthScaffold extends StatelessWidget {
  const _AuthScaffold({
    required this.title,
    required this.subtitle,
    required this.children,
  });
  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 30, 24, 28),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: VestryColors.forest,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(
                    Icons.account_balance_rounded,
                    color: Colors.white,
                    size: 25,
                  ),
                ),
              ),
              const SizedBox(height: 25),
              Text(
                title,
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 7),
              Text(
                subtitle,
                style: const TextStyle(color: VestryColors.muted, height: 1.45),
              ),
              const SizedBox(height: 24),
              ...children,
            ],
          ),
        ),
      ),
    ),
  );
}

class _AuthMessage extends StatelessWidget {
  const _AuthMessage({required this.text, this.error = false});
  final String text;
  final bool error;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: error ? VestryColors.redWash : VestryColors.mint,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: error ? VestryColors.red : VestryColors.forestDark,
        fontSize: 12,
        height: 1.45,
      ),
    ),
  );
}
