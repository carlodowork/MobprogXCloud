import 'package:flutter/foundation.dart';

import '../models/branch.dart';
import '../models/owner_profile.dart';
import '../models/queue_room.dart';
import '../models/queue_ticket.dart';
import 'queuedrop_api_service.dart';
import 'queuedrop_cognito_auth.dart';

class OwnerSession {
  OwnerSession({required this.accessToken, this.refreshToken = ''});

  String accessToken;
  final String refreshToken;
}

class OwnerRoomQueue {
  const OwnerRoomQueue({
    required this.room,
    this.tickets = const [],
    this.error,
  });

  final QueueRoom room;
  final List<QueueTicket> tickets;
  final String? error;

  List<QueueTicket> get waiting =>
      tickets.where((t) => t.isWaiting).toList();

  List<QueueTicket> get active =>
      tickets.where((t) => t.isCalled || t.isServing).toList();

  int get waitingCount => error == null ? waiting.length : room.waitingCount;

  int countStatus(String status) =>
      tickets.where((t) => t.status == status).length;
}

class ActionResult {
  const ActionResult(this.ok, this.message);

  final bool ok;
  final String message;
}

class OwnerController extends ChangeNotifier {
  OwnerController({
    required this.session,
    QueueDropApiService? api,
    QueueDropCognitoAuth? auth,
  })  : _api = api ?? QueueDropApiService(),
        _auth = auth ?? QueueDropCognitoAuth();

  final OwnerSession session;
  final QueueDropApiService _api;
  final QueueDropCognitoAuth _auth;

  List<OwnerRoomQueue> _queues = const [];
  List<Branch> _branches = const [];
  String? _branchNotice;
  bool _loading = false;
  bool _busy = false;
  bool _sessionExpired = false;
  bool _needsOnboarding = false;
  bool _roleRequired = false;
  OwnerProfile? _profile;
  String? _error;
  String counterLabel = '';

  List<OwnerRoomQueue> get queues => _queues;

 
  List<Branch> get branches => _branches;


  String? get branchNotice => _branchNotice;
  bool get loading => _loading;
  bool get busy => _busy;
  bool get sessionExpired => _sessionExpired;


  bool get needsOnboarding => _needsOnboarding;


  bool get roleRequired => _roleRequired;

  OwnerProfile? get profile => _profile;
  String? get error => _error;

  Future<T> _authed<T>(
    Future<T> Function(String token) call, {
    required bool retryAfterRenew,
  }) async {
    try {
      return await call(session.accessToken);
    } on QueueDropApiException catch (e) {
      if (e.statusCode != 401) rethrow;
      await _renew();
      if (!retryAfterRenew) {
        throw const QueueDropApiException(
          'Your session was renewed. Please try the action again.',
          statusCode: 401,
        );
      }
      return await call(session.accessToken);
    }
  }

  Future<void> _renew() async {
    if (session.refreshToken.isEmpty) _expire();
    try {
      final response =
          await _auth.refreshSession(refreshToken: session.refreshToken);
      final result = response['AuthenticationResult'];
      final token = result is Map ? result['AccessToken'] : null;
      if (token is! String || token.isEmpty) _expire();
      session.accessToken = token;
    } on CognitoAuthException {
      _expire();
    }
  }

  Never _expire() {
    _sessionExpired = true;
    notifyListeners();
    throw const QueueDropApiException(
      'Your session has expired. Please sign in again.',
      statusCode: 401,
    );
  }

  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    _error = null;
    _needsOnboarding = false;
    _roleRequired = false;
    notifyListeners();
    try {

      final profile = await _authed(
        (token) => _api.getOwnerProfile(accessToken: token),
        retryAfterRenew: true,
      );
      _profile = profile;
      final branch = profile.branch;
      _branches = branch == null ? const [] : [branch];
      _branchNotice = branch == null
          ? 'The server did not return a branch for this account.'
          : null;
      _queues = await Future.wait(profile.queueRooms.map(_loadRoom));
    } on QueueDropApiException catch (e) {
      if (e.isOwnerBusinessMissing) {
        _clearData();
        _needsOnboarding = true;
      } else if (e.isOwnerRoleRequired) {
        _clearData();
        _roleRequired = true;
      } else {
        _error = e.message;
        _branchNotice ??= e.message;
      }
    }
    _loading = false;
    notifyListeners();
  }

  void _clearData() {
    _profile = null;
    _queues = const [];
    _branches = const [];
    _branchNotice = null;
  }

  Future<OwnerRoomQueue> _loadRoom(QueueRoom room) async {
    QueueRoom merged = room;
    String? error;
    List<QueueTicket> tickets = const [];
    try {
      tickets = await _authed(
        (token) => _api.getRoomTickets(roomId: room.roomId, accessToken: token),
        retryAfterRenew: true,
      );
    } on QueueDropApiException catch (e) {
      error = e.message;
    }
    try {
      merged = room.mergedWith(await _api.getPublicRoom(room.roomId));
    } on QueueDropApiException {
      merged = room;
    }
    return OwnerRoomQueue(room: merged, tickets: tickets, error: error);
  }

  Future<ActionResult> _mutate(
    Future<String> Function(String token) action,
  ) async {
    if (_busy) {
      return const ActionResult(false, 'Please wait for the current action to finish.');
    }
    _busy = true;
    notifyListeners();
    ActionResult result;
    try {
      final message = await _authed(action, retryAfterRenew: false);
      result = ActionResult(true, message);
    } on QueueDropApiException catch (e) {
      result = ActionResult(false, e.message);
    }
    _loading = false;
    await load();
    _busy = false;
    notifyListeners();
    return result;
  }

  Future<ActionResult> callNext(String roomId) => _mutate((token) async {
        final ticket = await _api.callNext(
          roomId: roomId,
          accessToken: token,
          stationLabel: counterLabel,
        );
        return ticket == null || ticket.ticketNo == 0
            ? 'Called the next customer.'
            : 'Called ticket #${ticket.ticketNo}.';
      });

  Future<ActionResult> startServing(QueueTicket ticket) =>
      _mutate((token) async {
        await _api.startServing(ticketId: ticket.ticketId, accessToken: token);
        return 'Started serving #${ticket.ticketNo}.';
      });

  Future<ActionResult> complete(QueueTicket ticket) => _mutate((token) async {
        await _api.completeTicket(ticketId: ticket.ticketId, accessToken: token);
        return 'Completed #${ticket.ticketNo}.';
      });

  Future<ActionResult> noShow(QueueTicket ticket) => _mutate((token) async {
        await _api.markNoShow(ticketId: ticket.ticketId, accessToken: token);
        return 'Marked #${ticket.ticketNo} as no-show.';
      });

  Future<ActionResult> addService({
    required String roomId,
    required String name,
    required int minutes,
  }) =>
      _mutate((token) async {
        await _api.addService(
          roomId: roomId,
          accessToken: token,
          name: name,
          averageDurationMinutes: minutes,
        );
        return 'Service "$name" added.';
      });

  @override
  void dispose() {
    _auth.close();
    _api.close();
    super.dispose();
  }
}
