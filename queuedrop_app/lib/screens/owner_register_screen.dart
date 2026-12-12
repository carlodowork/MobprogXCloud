import 'package:flutter/material.dart';

import '../service/queuedrop_cognito_auth.dart';
import '../widgets/qd_widgets.dart';
import 'owner_confirm_email_screen.dart';
import 'owner_login_screen.dart';

class OwnerRegisterScreen extends StatefulWidget {
  const OwnerRegisterScreen({super.key});

  @override
  State<OwnerRegisterScreen> createState() => _OwnerRegisterScreenState();
}

class _OwnerRegisterScreenState extends State<OwnerRegisterScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _auth = QueueDropCognitoAuth();

  bool _loading = false;
  bool _obscure = true;
  String? _emailError;
  String? _passwordError;
  String? _confirmError;
  String? _formError;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _auth.close();
    super.dispose();
  }

  Future<void> _register() async {
    if (_loading) return;
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    setState(() {
      _emailError = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)
          ? null
          : 'Enter a valid email address';
      _passwordError = password.length >= 8 ? null : 'Use at least 8 characters';
      _confirmError =
          password == _confirmController.text ? null : 'Passwords do not match';
      _formError = null;
    });
    if (_emailError != null || _passwordError != null || _confirmError != null) {
      return;
    }

    setState(() => _loading = true);
    try {
      await _auth.signUp(email: email, password: password);
      if (!mounted) return;
      _openConfirmation(email, password);
    } on CognitoAuthException catch (e) {
      if (e.code == 'UsernameExistsException') {
        try {
          await _auth.resendConfirmationCode(email: email);
          if (mounted) _openConfirmation(email, password);
          return;
        } on CognitoAuthException {
          if (!mounted) return;
        }
      }
      if (!mounted) return;
      setState(() {
        _formError = e.code == 'UsernameExistsException'
            ? 'An account with this email already exists. Log in instead, or confirm the email if you have not yet.'
            : e.message;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openConfirmation(String email, String password) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => OwnerConfirmEmailScreen(email: email, password: password),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Create Owner Account')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_formError != null) ...[
                    QdNotice(kind: QdNoticeKind.error, message: _formError!),
                    const SizedBox(height: 16),
                  ],
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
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
                    textInputAction: TextInputAction.next,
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
                  const SizedBox(height: 16),
                  TextField(
                    controller: _confirmController,
                    obscureText: _obscure,
                    onSubmitted: (_) => _register(),
                    decoration: InputDecoration(
                      labelText: 'Confirm password',
                      errorText: _confirmError,
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _loading ? null : _register,
                    child: QdBusyLabel(busy: _loading, label: 'Create Account'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _loading
                        ? null
                        : () => Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const OwnerLoginScreen(),
                              ),
                            ),
                    child: Text(
                      'Already have an account? Log in',
                      style: TextStyle(color: scheme.primary),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
