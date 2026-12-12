import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/branch_lookup.dart';
import '../models/guest_session.dart';
import '../models/owner_profile.dart';
import '../models/queue_room.dart';
import '../models/queue_service_item.dart';
import '../models/queue_ticket.dart';

typedef JsonMap = Map<String, dynamic>;

class QueueDropApiException implements Exception {
  const QueueDropApiException(this.message, {this.statusCode, this.errorCode});

  final String message;
  final int? statusCode;


  final String? errorCode;


  bool get isOwnerBusinessMissing =>
      statusCode == 404 && errorCode == ownerBusinessNotFoundCode;

  static const String ownerBusinessNotFoundCode = 'OWNER_BUSINESS_NOT_FOUND';
  static const String ownerRoleRequiredCode = 'OWNER_ROLE_REQUIRED';


  bool get isOwnerRoleRequired =>
      statusCode == 403 && errorCode == ownerRoleRequiredCode;

  bool get isConnectivityProblem => statusCode == null;

  @override
  String toString() => message;
}

class QueueDropApiService {
  QueueDropApiService({http.Client? client})
      : _client = client ?? _DebugLoggingClient(http.Client());

  final http.Client _client;

  static const Duration _timeout = Duration(seconds: 15);
  static final RegExp _joinCodePattern = RegExp(r'^\d{6}$');

  Uri _uri(String path) => Uri.https(AppConfig.apiHost, path);

  Map<String, String> _headers({String? bearerToken, bool hasBody = false}) {
    final headers = <String, String>{'Accept': 'application/json'};
    if (hasBody) headers['Content-Type'] = 'application/json';
    if (bearerToken != null && bearerToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $bearerToken';
    }
    return headers;
  }

  Future<dynamic> _send(Future<http.Response> Function() request) async {
    try {
      final response = await request().timeout(_timeout);
      return _decode(response);
    } on QueueDropApiException {
      rethrow;
    } on SocketException {
      throw const QueueDropApiException(
        'No internet connection. Check your network and try again.',
      );
    } on http.ClientException {
      throw const QueueDropApiException(
        'Could not reach the server. Check your connection. If you are running in a web browser, the API may be blocking this origin (CORS).',
      );
    } on TimeoutException {
      throw const QueueDropApiException(
        'The request timed out. Refresh to check the latest status before trying again.',
      );
    } on FormatException {
      throw const QueueDropApiException(
        'Could not read the data returned by the server.',
      );
    } catch (_) {
      throw const QueueDropApiException(
        'Something went wrong. Please try again.',
      );
    }
  }

  dynamic _decode(http.Response response) {
    final ok = response.statusCode >= 200 && response.statusCode < 300;
    dynamic body;
    if (response.body.trim().isNotEmpty) {
      try {
        body = json.decode(response.body);
      } on FormatException {
        if (ok) rethrow;
      }
    }
    if (ok) return body ?? <String, dynamic>{};
    throw QueueDropApiException(
      _messageFor(response.statusCode, _serverMessage(body)),
      statusCode: response.statusCode,
      errorCode: _serverErrorCode(body),
    );
  }

  /// Looks for a code like OWNER_BUSINESS_NOT_FOUND in the usual places
  /// (top level or nested under "error").
  String? _serverErrorCode(dynamic body) {
    final pattern = RegExp(r'^[A-Z][A-Z0-9_]+$');
    String? pick(dynamic map) {
      if (map is! Map) return null;
      for (final key in const ['code', 'errorCode', 'error_code', 'error']) {
        final value = map[key];
        if (value is String && pattern.hasMatch(value.trim())) {
          return value.trim();
        }
      }
      return null;
    }

    return pick(body) ?? (body is Map ? pick(body['error']) : null);
  }

  String _serverMessage(dynamic body) {
    if (body is Map) {
      final message = body['message'] ?? body['error'];
      if (message is String) return message.trim();
    }
    return '';
  }

  String _messageFor(int code, String serverMessage) {
    switch (code) {
      case 400:
        return serverMessage.isNotEmpty
            ? serverMessage
            : 'Invalid input. Please check your details.';
      case 401:
        return 'Your session has expired or is not authorized. Please sign in or scan again.';
      case 403:
        return serverMessage.isNotEmpty
            ? serverMessage
            : 'You do not have access to this resource.';
      case 404:
        return serverMessage.isNotEmpty
            ? serverMessage
            : 'The requested item was not found.';
      case 409:
        return serverMessage.isNotEmpty
            ? serverMessage
            : 'This action conflicts with the current state of the queue.';
      case 429:
        return 'Too many requests. Please wait a moment and try again.';
      default:
        if (code >= 500) return 'Server error ($code). Please try again later.';
        return serverMessage.isNotEmpty
            ? serverMessage
            : 'Request failed ($code).';
    }
  }

  JsonMap _map(dynamic data) {
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const QueueDropApiException('Unexpected response format from server.');
  }

  List<JsonMap> _items(dynamic data, List<String> keys) {
    dynamic raw = data;
    if (data is Map) {
      raw = null;
      for (final key in keys) {
        if (data[key] is List) {
          raw = data[key];
          break;
        }
      }
    }
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<GuestSession> createGuestSession(String deviceId) async {
    final data = await _send(
      () => _client.post(
        _uri(AppConfig.guestSessionsPath),
        headers: _headers(hasBody: true),
        body: json.encode({'deviceId': deviceId}),
      ),
    );
    return GuestSession.fromJson(_map(data));
  }

  /// Resolves a branch join code to the branch and all of its rooms.
  Future<BranchLookup> resolveBranchByCode(String joinCode) async {
    if (!_joinCodePattern.hasMatch(joinCode)) {
      throw const QueueDropApiException('The queue code must be exactly 6 digits.');
    }
    try {
      final data = await _send(
        () => _client.get(
          _uri(AppConfig.roomByCodePath(joinCode)),
          headers: _headers(),
        ),
      );
      final lookup = BranchLookup.fromJson(_map(data), joinCode: joinCode);
      if (lookup.rooms.isEmpty) {
        throw const QueueDropApiException(
          'This branch does not have any queue rooms open right now.',
        );
      }
      return lookup;
    } on QueueDropApiException catch (e) {
      if (e.statusCode == 404) {
        throw const QueueDropApiException(
          'No branch was found for that code. Check the QR code and try again.',
          statusCode: 404,
        );
      }
      rethrow;
    }
  }

  /// GET /v1/owner/me. 404 OWNER_BUSINESS_NOT_FOUND and 403
  /// OWNER_ROLE_REQUIRED are thrown as QueueDropApiException with errorCode.
  /// The branch join code comes from branch.joinCode, never from the rooms.
  Future<OwnerProfile> getOwnerProfile({required String accessToken}) async {
    final data = await _send(
      () => _client.get(
        _uri(AppConfig.ownerMePath),
        headers: _headers(bearerToken: accessToken),
      ),
    );
    return OwnerProfile.fromJson(_map(data));
  }

  /// POST /v1/owner/onboarding (201 first registration, 200 rooms added).
  Future<OnboardingResult> submitOwnerOnboarding({
    required String accessToken,
    required Map<String, dynamic> payload,
  }) async {
    final data = await _send(
      () => _client.post(
        _uri(AppConfig.ownerOnboardingPath),
        headers: _headers(bearerToken: accessToken, hasBody: true),
        body: json.encode(payload),
      ),
    );
    return OnboardingResult.fromJson(_map(data));
  }

  Future<List<QueueServiceItem>> getRoomServices(String roomId) async {
    final data = await _send(
      () => _client.get(
        _uri(AppConfig.roomServicesPath(roomId)),
        headers: _headers(),
      ),
    );
    return _items(data, ['services', 'items'])
        .map(QueueServiceItem.fromJson)
        .toList();
  }

  Future<QueueRoom> getPublicRoom(String roomId) async {
    final data = await _send(
      () => _client.get(
        _uri(AppConfig.roomPublicPath(roomId)),
        headers: _headers(),
      ),
    );
    final room = QueueRoom.fromJson(_map(data));
    return room.roomId.isEmpty
        ? QueueRoom(
            roomId: roomId,
            roomName: room.roomName,
            status: room.status,
            nowServing: room.nowServing,
            waitingCount: room.waitingCount,
          )
        : room;
  }

  Future<QueueTicket> joinQueue({
    required String roomId,
    required String guestToken,
    required String nickname,
    required String serviceId,
  }) async {
    final data = await _send(
      () => _client.post(
        _uri(AppConfig.roomTicketsPath(roomId)),
        headers: _headers(bearerToken: guestToken, hasBody: true),
        body: json.encode({'nickname': nickname, 'serviceId': serviceId}),
      ),
    );
    final ticket = QueueTicket.fromJson(_map(data));
    if (ticket.ticketId.isEmpty) {
      throw const QueueDropApiException(
        'The server did not return a ticket. Check your queue status before trying again.',
      );
    }
    return ticket;
  }

  Future<QueueTicket> getTicketDetails({
    required String ticketId,
    required String guestToken,
  }) async {
    final data = await _send(
      () => _client.get(
        _uri(AppConfig.ticketDetailsPath(ticketId)),
        headers: _headers(bearerToken: guestToken),
      ),
    );
    return QueueTicket.fromJson(_map(data));
  }

  Future<QueueTicket?> getActiveTicket({
    required String roomId,
    required String guestToken,
  }) async {
    try {
      final data = await _send(
        () => _client.get(
          _uri(AppConfig.roomActiveTicketPath(roomId)),
          headers: _headers(bearerToken: guestToken),
        ),
      );
      final ticket = QueueTicket.fromJson(_map(data));
      return ticket.ticketId.isEmpty ? null : ticket;
    } on QueueDropApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<void> leaveQueue({
    required String ticketId,
    required String guestToken,
  }) async {
    await _send(
      () => _client.post(
        _uri(AppConfig.ticketLeavePath(ticketId)),
        headers: _headers(bearerToken: guestToken),
      ),
    );
  }

  Future<List<QueueTicket>> getRoomTickets({
    required String roomId,
    required String accessToken,
  }) async {
    final data = await _send(
      () => _client.get(
        _uri(AppConfig.roomTicketsPath(roomId)),
        headers: _headers(bearerToken: accessToken),
      ),
    );
    return _items(data, ['tickets', 'items'])
        .map(QueueTicket.fromJson)
        .toList();
  }

  Future<QueueTicket?> callNext({
    required String roomId,
    required String accessToken,
    String? stationLabel,
  }) async {
    final label = stationLabel?.trim() ?? '';
    final hasBody = label.isNotEmpty;
    final data = await _send(
      () => _client.post(
        _uri(AppConfig.callNextPath(roomId)),
        headers: _headers(bearerToken: accessToken, hasBody: hasBody),
        body: hasBody ? json.encode({'stationLabel': label}) : null,
      ),
    );
    if (data is! Map) return null;
    final ticket = QueueTicket.fromJson(Map<String, dynamic>.from(data));
    return ticket.ticketId.isEmpty ? null : ticket;
  }

  Future<void> startServing({
    required String ticketId,
    required String accessToken,
  }) =>
      _postTicketAction(AppConfig.startTicketPath(ticketId), accessToken);

  Future<void> completeTicket({
    required String ticketId,
    required String accessToken,
  }) =>
      _postTicketAction(AppConfig.completeTicketPath(ticketId), accessToken);

  Future<void> markNoShow({
    required String ticketId,
    required String accessToken,
  }) =>
      _postTicketAction(AppConfig.noShowTicketPath(ticketId), accessToken);

  Future<void> _postTicketAction(String path, String accessToken) async {
    await _send(
      () => _client.post(_uri(path), headers: _headers(bearerToken: accessToken)),
    );
  }

  Future<void> addService({
    required String roomId,
    required String accessToken,
    required String name,
    required int averageDurationMinutes,
  }) async {
    await _send(
      () => _client.post(
        _uri(AppConfig.roomServicesPath(roomId)),
        headers: _headers(bearerToken: accessToken, hasBody: true),
        body: json.encode({
          'name': name,
          'averageDurationMinutes': averageDurationMinutes,
        }),
      ),
    );
  }

  void close() => _client.close();
}

class _DebugLoggingClient extends http.BaseClient {
  _DebugLoggingClient(this._inner);

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    try {
      final response = await _inner.send(request);
      if (kDebugMode) {
        debugPrint(
          '[QueueDrop API] ${request.method} ${request.url.path} -> HTTP ${response.statusCode}',
        );
      }
      return response;
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[QueueDrop API] ${request.method} ${request.url.path} -> no response (${e.runtimeType})',
        );
      }
      rethrow;
    }
  }

  @override
  void close() => _inner.close();
}
