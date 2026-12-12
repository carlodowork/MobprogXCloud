import '../models/guest_session.dart';
import 'queuedrop_api_service.dart';
import 'token_storage_service.dart';

class GuestSessionManager {
  GuestSessionManager({
    required QueueDropApiService api,
    TokenStorageService? storage,
  })  : _api = api,
        _storage = storage ?? TokenStorageService();

  final QueueDropApiService _api;
  final TokenStorageService _storage;

  Future<String> getToken({bool forceNew = false}) async {
    if (!forceNew) {
      final token = await _storage.getGuestToken();
      final expiresAt = await _storage.getGuestExpiresAt();
      if (token != null &&
          token.isNotEmpty &&
          !GuestSession.isExpiredAt(expiresAt)) {
        return token;
      }
    }
    final deviceId = await _storage.getOrCreateDeviceId();
    final session = await _api.createGuestSession(deviceId);
    if (session.guestToken.isEmpty) {
      throw const QueueDropApiException(
        'The server did not return a guest session. Please try again.',
      );
    }
    await _storage.saveGuestSession(
      sessionId: session.sessionId,
      guestToken: session.guestToken,
      expiresAt: session.expiresAt,
    );
    return session.guestToken;
  }
}
