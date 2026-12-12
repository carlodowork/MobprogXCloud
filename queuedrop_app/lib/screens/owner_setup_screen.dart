import 'package:flutter/material.dart';

import '../models/owner_profile.dart';
import '../models/owner_setup_draft.dart';
import '../service/owner_controller.dart';
import '../service/queuedrop_api_service.dart';
import '../service/queuedrop_cognito_auth.dart';
import '../widgets/qd_widgets.dart';
import 'setup_complete_screen.dart';

class OwnerSetupScreen extends StatefulWidget {
  const OwnerSetupScreen({super.key, required this.session, this.apiService});

  final OwnerSession session;
  final QueueDropApiService? apiService;

  @override
  State<OwnerSetupScreen> createState() => _OwnerSetupScreenState();
}

class _RoomFields {
  _RoomFields()
      : name = TextEditingController(),
        minutes = TextEditingController(text: '15');

  final TextEditingController name;
  final TextEditingController minutes;

  void dispose() {
    name.dispose();
    minutes.dispose();
  }
}

class _OwnerSetupScreenState extends State<OwnerSetupScreen> {
  late final QueueDropApiService _api = widget.apiService ?? QueueDropApiService();
  final QueueDropCognitoAuth _auth = QueueDropCognitoAuth();

  final _business = TextEditingController();
  final _type = TextEditingController();
  final _branch = TextEditingController();
  final _address = TextEditingController();
  final _contact = TextEditingController();
  final List<_RoomFields> _rooms = [_RoomFields()];

  QueueStructure _structure = QueueStructure.multiple;
  int _step = 0;
  bool _saving = false;
  String _idToken = '';
  String? _formError;
  final Map<String, String> _fieldErrors = {};
  String? _roomsError;

  @override
  void dispose() {
    _business.dispose();
    _type.dispose();
    _branch.dispose();
    _address.dispose();
    _contact.dispose();
    for (final r in _rooms) {
      r.dispose();
    }
    _auth.close();
    if (widget.apiService == null) _api.close();
    super.dispose();
  }



  bool _validateDetails() {
    final errors = <String, String>{};
    void need(String key, TextEditingController c, String label, int max) {
      final v = c.text.trim();
      if (v.isEmpty) {
        errors[key] = 'Enter the $label';
      } else if (v.length > max) {
        errors[key] = 'Use $max characters or fewer';
      }
    }

    need('business', _business, 'business name', 100);
    need('type', _type, 'business type', 80);
    need('branch', _branch, 'branch name', 100);
    need('address', _address, 'business address', 300);
    need('contact', _contact, 'contact number', 30);
    setState(() {
      _fieldErrors
        ..clear()
        ..addAll(errors);
    });
    return errors.isEmpty;
  }

  bool _validateRooms() {
    String? problem;
    final seen = <String>{};
    for (final r in _rooms) {
      final name = r.name.text.trim();
      final minutes = int.tryParse(r.minutes.text.trim());
      if (name.isEmpty) {
        problem = 'Give every room or job type a name.';
        break;
      }
      if (name.length > 80) {
        problem = 'Room names can be at most 80 characters.';
        break;
      }
      if (!seen.add(name.toLowerCase())) {
        problem = '"$name" is listed twice. Room names must be different.';
        break;
      }
      if (minutes == null || minutes < 1 || minutes > 480) {
        problem = 'Average time for "$name" must be 1 to 480 minutes.';
        break;
      }
    }
    setState(() => _roomsError = problem);
    return problem == null;
  }

  // ---- actions ----

  void _next() {
    if (_validateDetails()) setState(() => _step = 1);
  }

  void _addRoom() {
    if (_rooms.length >= 20) return;
    setState(() => _rooms.add(_RoomFields()));
  }

  void _removeRoom(int index) {
    if (_rooms.length <= 1) return;
    setState(() => _rooms.removeAt(index).dispose());
  }

  void _setStructure(QueueStructure value) {
    setState(() {
      _structure = value;
      if (value == QueueStructure.single) {
        while (_rooms.length > 1) {
          _rooms.removeLast().dispose();
        }
      }
    });
  }

  OwnerSetupDraft _buildDraft() {
    final draft = OwnerSetupDraft()
      ..businessName = _business.text
      ..businessType = _type.text
      ..branchName = _branch.text
      ..businessAddress = _address.text
      ..contactNumber = _contact.text
      ..structure = _structure;
    draft.rooms
      ..clear()
      ..addAll([
        for (final r in _rooms)
          RoomDraft(
            name: r.name.text,
            minutes: int.tryParse(r.minutes.text.trim()) ?? 15,
          ),
      ]);
    return draft;
  }

  Future<void> _refreshSession() async {
    final response =
        await _auth.refreshSession(refreshToken: widget.session.refreshToken);
    final result = response['AuthenticationResult'];
    final token = result is Map ? result['AccessToken'] : null;
    if (token is! String || token.isEmpty) {
      throw CognitoAuthException('No access token returned.', const {});
    }
    widget.session.accessToken = token;
    final idToken = result is Map ? result['IdToken'] : null;
    _idToken = idToken is String ? idToken : '';
  }

  bool _isEmailUnverified(QueueDropApiException e) =>
      e.message.toLowerCase().contains('verify your email');

  Future<OnboardingResult> _submit(Map<String, dynamic> payload) async {
    Future<OnboardingResult> send(String token) =>
        _api.submitOwnerOnboarding(accessToken: token, payload: payload);

    try {
      return await send(widget.session.accessToken);
    } on QueueDropApiException catch (e) {
      if (!_isEmailUnverified(e)) rethrow;
    }

    try {
      await _ensureEmailVerified();
      await _refreshSession();
    } on CognitoAuthException catch (e) {
      throw QueueDropApiException(e.message, statusCode: 400);
    }

    try {
      return await send(widget.session.accessToken);
    } on QueueDropApiException catch (e) {
      if (!_isEmailUnverified(e) || _idToken.isEmpty) rethrow;
      return send(_idToken);
    }
  }

  Future<void> _ensureEmailVerified() async {
    final token = widget.session.accessToken;
    if (await _auth.isEmailVerified(accessToken: token)) return;
    await _auth.sendEmailVerificationCode(accessToken: token);
    final code = await _askForCode();
    if (code == null || code.isEmpty) {
      throw const QueueDropApiException(
        'Verify your email to finish setting up your business.',
        statusCode: 400,
      );
    }
    await _auth.verifyEmail(accessToken: token, code: code);
  }

  Future<String?> _askForCode() async {
    if (!mounted) return null;
    var code = '';
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Verify your email'),
        content: TextField(
          autofocus: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          onChanged: (value) => code = value.trim(),
          decoration: const InputDecoration(
            labelText: 'Verification code',
            helperText: 'Enter the code sent to your email.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, code),
            child: const Text('Verify'),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_validateDetails()) {
      setState(() => _step = 0);
      return;
    }
    if (!_validateRooms()) return;

    setState(() {
      _saving = true;
      _formError = null;
    });

    final payload = _buildDraft().toPayload();
    var branchName = _branch.text.trim();
    var joinCode = '';
    var needsRefresh = true;

    try {
      try {
        final result = await _submit(payload);
        branchName = result.branchName;
        joinCode = result.joinCode;
        needsRefresh = result.requiresTokenRefresh;
      } on QueueDropApiException catch (e) {
        if (!e.isConnectivityProblem) rethrow;

        var alreadySaved = false;
        try {
          final profile =
              await _api.getOwnerProfile(accessToken: widget.session.accessToken);
          alreadySaved = profile.branch != null;
        } on QueueDropApiException {
          alreadySaved = false;
        }
        if (!alreadySaved) {
          throw const QueueDropApiException(
            'We could not confirm whether your setup was saved. Check your connection and tap Finish Setup again.',
          );
        }
        needsRefresh = false;
      }

      if (needsRefresh) {
        try {
          await _refreshSession();
        } on CognitoAuthException {
          if (!mounted) return;
          setState(() {
            _formError =
                'Your business was saved, but we could not refresh your sign-in. Go back to Home and log in as an owner to continue.';
          });
          return;
        }
      }


      try {
        final profile =
            await _api.getOwnerProfile(accessToken: widget.session.accessToken);
        final b = profile.branch;
        if (b != null) {
          if (b.name.isNotEmpty) branchName = b.name;
          if (b.joinCode.isNotEmpty) joinCode = b.joinCode;
        }
      } on QueueDropApiException {
        // Fall back to the onboarding response values.
      }

      if (!mounted) return;
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => SetupCompleteScreen(
            branchName: branchName,
            joinCode: joinCode,
            session: widget.session,
          ),
        ),
      );
    } on QueueDropApiException catch (e) {
      if (!mounted) return;
      setState(() => _formError = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }


  Widget _field(
    TextEditingController controller,
    String label,
    String key, {
    String? hint,
    TextCapitalization caps = TextCapitalization.none,
    TextInputType? keyboard,
  }) {
    return TextField(
      controller: controller,
      textCapitalization: caps,
      keyboardType: keyboard,
      enabled: !_saving,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        errorText: _fieldErrors[key],
      ),
    );
  }

  Widget _detailsStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _field(_business, 'Business name', 'business',
            hint: 'e.g. ABC Salon', caps: TextCapitalization.words),
        const SizedBox(height: 16),
        _field(_type, 'Business type', 'type',
            hint: 'e.g. Salon / Beauty', caps: TextCapitalization.words),
        const SizedBox(height: 16),
        _field(_branch, 'Branch name', 'branch',
            hint: 'e.g. Main Branch', caps: TextCapitalization.words),
        const SizedBox(height: 16),
        _field(_address, 'Business address', 'address',
            caps: TextCapitalization.words),
        const SizedBox(height: 16),
        _field(_contact, 'Contact number', 'contact',
            keyboard: TextInputType.phone),
      ],
    );
  }

  Widget _roomsStep() {
    final scheme = Theme.of(context).colorScheme;
    final single = _structure == QueueStructure.single;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RadioGroup<QueueStructure>(
          groupValue: _structure,
          onChanged: (value) {
            if (!_saving && value != null) _setStructure(value);
          },
          child: const Column(
            children: [
              RadioListTile<QueueStructure>(
                contentPadding: EdgeInsets.zero,
                value: QueueStructure.multiple,
                title: Text('Multiple rooms / job types'),
                subtitle: Text('Each one has its own queue.'),
              ),
              RadioListTile<QueueStructure>(
                contentPadding: EdgeInsets.zero,
                value: QueueStructure.single,
                title: Text('Single room / job type'),
                subtitle: Text('One queue for the whole branch.'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < _rooms.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _rooms[i].name,
                    enabled: !_saving,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText:
                          single ? 'Room / job type' : 'Room / job type ${i + 1}',
                      hintText: 'e.g. Haircut',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _rooms[i].minutes,
                    enabled: !_saving,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Avg. minutes'),
                  ),
                ),
                if (_rooms.length > 1)
                  IconButton(
                    tooltip: 'Remove room',
                    onPressed: _saving ? null : () => _removeRoom(i),
                    icon: const Icon(Icons.delete_outline),
                  ),
              ],
            ),
          ),
        if (!single)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _saving || _rooms.length >= 20 ? null : _addRoom,
              icon: const Icon(Icons.add),
              label: const Text('Add Another Room'),
            ),
          ),
        if (_roomsError != null) ...[
          const SizedBox(height: 8),
          Text(_roomsError!, style: TextStyle(color: scheme.error)),
        ],
        const SizedBox(height: 8),
        Text(
          'Each room gets one service with the same name. You can add more services later from the Queues tab.',
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final last = _step == 1;

    return PopScope(
      canPop: _step == 0 && !_saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving && _step > 0) setState(() => _step--);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(last ? 'Add Rooms / Job Types' : 'Set Up Your Business'),
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Step ${_step + 1} of 2',
                      style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      last
                          ? 'Create the queues your customers can join.'
                          : 'Tell us about your business and first branch.',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 20),
                    if (_formError != null) ...[
                      QdNotice(kind: QdNoticeKind.error, message: _formError!),
                      const SizedBox(height: 16),
                    ],
                    last ? _roomsStep() : _detailsStep(),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _saving ? null : (last ? _save : _next),
                      child: QdBusyLabel(
                        busy: _saving,
                        label: last ? 'Finish Setup' : 'Next',
                      ),
                    ),
                    if (last) ...[
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed:
                            _saving ? null : () => setState(() => _step = 0),
                        child: const Text('Back'),
                      ),
                    ],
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
