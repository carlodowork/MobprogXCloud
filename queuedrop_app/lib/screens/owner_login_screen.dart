import 'package:flutter/material.dart';

import '../service/queuedrop_cognito_auth.dart';
import '../service/owner_controller.dart';
import '../service/token_storage_service.dart';
import '../widgets/qd_widgets.dart';
import 'owner_confirm_email_screen.dart';
import 'owner_dashboard_screen.dart';

class OwnerLoginScreen extends StatefulWidget {
  const OwnerLoginScreen({super.key, this.initialEmail, this.notice});


  final String? initialEmail;

  final String? notice;

  @override
  State<OwnerLoginScreen> createState() => _OwnerLoginScreenState();
}

class _OwnerLoginScreenState extends State<OwnerLoginScreen> {
  late final _emailController =
      TextEditingController(text: widget.initialEmail ?? '');
  final _passwordController = TextEditingController();
  final _cognitoAuth = QueueDropCognitoAuth();
  final _storage = TokenStorageService();

  bool _loading = false;
  bool _obscure = true;
  String? _emailError;
  String? _passwordError;
  String? _formError;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _cognitoAuth.close();
    super.dispose();
  }

  Future<void> _login() async {
    if (_loading) return;
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    setState(() {
      _emailError = email.isEmpty ? 'Enter your email' : null;
      _passwordError = password.isEmpty ? 'Enter your password' : null;
      _formError = null;
    });
    if (_emailError != null || _passwordError != null) return;

    setState(() => _loading = true);
    try {
      final response = await _cognitoAuth.signIn(username: email, password: password);

      if (response['ChallengeName'] != null) {
        setState(() {
          _formError =
              'This account must complete a sign-in step (${response['ChallengeName']}) that this app does not support yet. Contact your administrator.';
        });
        return;
      }

      final result = response['AuthenticationResult'];
      final accessToken = result is Map ? result['AccessToken'] : null;
      final refreshToken = result is Map ? result['RefreshToken'] : null;

      if (accessToken is! String || accessToken.isEmpty) {
        setState(() => _formError = 'Sign-in did not return an access token. Please try again.');
        return;
      }

      await _storage.saveOwnerToken(accessToken);
      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => OwnerDashboardScreen(
            session: OwnerSession(
              accessToken: accessToken,
              refreshToken: refreshToken is String ? refreshToken : '',
            ),
          ),
        ),
      );
    } on CognitoAuthException catch (e) {
      if (await _resumeConfirmation(e, email, password)) return;
      if (!mounted) return;
      setState(() {
        _formError = e.code == 'UserNotConfirmedException'
            ? 'Your email has not been confirmed yet. Confirm it first, then sign in.'
            : e.message;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<bool> _resumeConfirmation(
    CognitoAuthException error,
    String email,
    String password,
  ) async {
    const codes = {
      'NotAuthorizedException',
      'UserNotFoundException',
      'UserNotConfirmedException',
    };
    if (!codes.contains(error.code)) return false;
    try {
      await _cognitoAuth.signIn(
        username: QueueDropCognitoAuth.usernameFor(email),
        password: password,
      );
      return false;
    } on CognitoAuthException catch (e) {
      if (e.code != 'UserNotConfirmedException') return false;
    }
    try {
      await _cognitoAuth.resendConfirmationCode(email: email);
    } on CognitoAuthException catch (e) {
      if (e.code != 'LimitExceededException') return false;
    }
    if (!mounted) return true;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => OwnerConfirmEmailScreen(email: email, password: password),
      ),
    );
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Owner Login')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: QdLogo(size: 72)),
                    const SizedBox(height: 16),
                    Text(
                      'Sign in',
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Log in with your owner email and password to manage your business and queues.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 24),
                    if (widget.notice != null && _formError == null) ...[
                      QdNotice(message: widget.notice!),
                      const SizedBox(height: 16),
                    ],
                    if (_formError != null) ...[
                      QdNotice(kind: QdNoticeKind.error, message: _formError!),
                      const SizedBox(height: 16),
                    ],
                    TextField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'Email',
                        errorText: _emailError,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _passwordController,
                      obscureText: _obscure,
                      autofillHints: const [AutofillHints.password],
                      onSubmitted: (_) => _login(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        errorText: _passwordError,
                        suffixIcon: IconButton(
                          tooltip: _obscure ? 'Show password' : 'Hide password',
                          icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _loading ? null : _login,
                      child: QdBusyLabel(busy: _loading, label: 'Sign In'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
