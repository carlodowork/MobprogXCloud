import 'dart:async';

import 'package:flutter/material.dart';

import '../service/owner_controller.dart';
import '../service/queuedrop_cognito_auth.dart';
import '../service/token_storage_service.dart';
import '../widgets/qd_widgets.dart';
import 'owner_login_screen.dart';
import 'owner_setup_screen.dart';


class OwnerConfirmEmailScreen extends StatefulWidget {
  const OwnerConfirmEmailScreen({
    super.key,
    required this.email,
    required this.password,
  });

  final String email;
  final String password;

  @override
  State<OwnerConfirmEmailScreen> createState() => _OwnerConfirmEmailScreenState();
}

class _OwnerConfirmEmailScreenState extends State<OwnerConfirmEmailScreen> {
  static const int _cooldownSeconds = 60;

  final _codeController = TextEditingController();
  final _auth = QueueDropCognitoAuth();
  final _storage = TokenStorageService();

  Timer? _timer;
  int _cooldown = _cooldownSeconds;
  bool _confirming = false;
  bool _resending = false;
  String? _codeError;
  String? _formError;
  String? _info;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _codeController.dispose();
    _auth.close();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = _cooldownSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _cooldown = _cooldown > 0 ? _cooldown - 1 : 0);
      if (_cooldown == 0) timer.cancel();
    });
  }

  Future<void> _confirm() async {
    if (_confirming) return;
    final code = _codeController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _codeError = 'Enter the 6-digit code from your email');
      return;
    }
    setState(() {
      _codeError = null;
      _formError = null;
      _info = null;
      _confirming = true;
    });
    try {
      await _auth.confirmSignUp(email: widget.email, code: code);
    } on CognitoAuthException catch (e) {
      if (mounted) {
        setState(() {
          _formError = e.code == 'CodeMismatchException'
              ? 'That code is not correct. Check it and try again.'
              : e.code == 'ExpiredCodeException'
                  ? 'That code has expired. Request a new one.'
                  : e.code == 'AliasExistsException'
                      ? 'This email already belongs to another account. Log in instead.'
                      : e.message;
          _confirming = false;
        });
      }
      return;
    }

    // Email confirmed. Sign in so business setup can call the API.
    try {
      final response =
          await _auth.signIn(username: widget.email, password: widget.password);
      final result = response['AuthenticationResult'];
      final access = result is Map ? result['AccessToken'] : null;
      final refresh = result is Map ? result['RefreshToken'] : null;
      if (access is! String || access.isEmpty) {
        throw CognitoAuthException('No access token returned.', const {});
      }
      await _storage.saveOwnerToken(access);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => OwnerSetupScreen(
            session: OwnerSession(
              accessToken: access,
              refreshToken: refresh is String ? refresh : '',
            ),
          ),
        ),
      );
    } on CognitoAuthException {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => OwnerLoginScreen(
            initialEmail: widget.email,
            notice: 'Your email is verified. Log in to set up your business.',
          ),
        ),
      );
    }
  }

  Future<void> _resend() async {
    if (_resending || _cooldown > 0) return;
    setState(() {
      _resending = true;
      _formError = null;
      _info = null;
    });
    try {
      await _auth.resendConfirmationCode(email: widget.email);
      if (mounted) {
        setState(() => _info = 'A new code was sent to ${widget.email}.');
        _startCooldown();
      }
    } on CognitoAuthException catch (e) {
      if (mounted) {
        setState(() => _formError = e.code == 'LimitExceededException'
            ? 'Too many requests. Please wait a bit before asking for another code.'
            : e.message);
      }
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Verify Your Account')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.mark_email_read_outlined,
                      size: 64, color: theme.colorScheme.primary),
                  const SizedBox(height: 16),
                  Text(
                    'Verify Your Account',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'We sent a 6-digit verification code to ${widget.email}.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  if (_formError != null) ...[
                    QdNotice(kind: QdNoticeKind.error, message: _formError!),
                    const SizedBox(height: 16),
                  ],
                  if (_info != null) ...[
                    QdNotice(message: _info!),
                    const SizedBox(height: 16),
                  ],
                  TextField(
                    controller: _codeController,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 24, letterSpacing: 8),
                    onSubmitted: (_) => _confirm(),
                    decoration: InputDecoration(
                      labelText: 'Verification code',
                      counterText: '',
                      errorText: _codeError,
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _confirming ? null : _confirm,
                    child: QdBusyLabel(busy: _confirming, label: 'Verify Code'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _resending || _cooldown > 0 ? null : _resend,
                    child: Text(
                      _cooldown > 0
                          ? "Didn't receive the code? Resend Code (${_cooldown}s)"
                          : "Didn't receive the code? Resend Code",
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
