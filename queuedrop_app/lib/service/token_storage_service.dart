import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/active_ticket_snapshot.dart';

class TokenStorageService {
  static const _deviceIdKey = 'qd_device_id';
  static const _guestTokenKey = 'qd_guest_token';
  static const _sessionIdKey = 'qd_session_id';
  static const _expiresAtKey = 'qd_expires_at';
  static const _activeTicketKey = 'qd_active_ticket_snapshot';
  static const _ownerTokenKey = 'qd_owner_cognito_token';

  Future<String> getOrCreateDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    String? deviceId = prefs.getString(_deviceIdKey);
    if (deviceId == null || deviceId.isEmpty) {
      deviceId = const Uuid().v4();
      await prefs.setString(_deviceIdKey, deviceId);
    }
    return deviceId;
  }

  Future<void> saveGuestSession({
    required String sessionId,
    required String guestToken,
    required String expiresAt,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionIdKey, sessionId);
    await prefs.setString(_guestTokenKey, guestToken);
    await prefs.setString(_expiresAtKey, expiresAt);
  }

  Future<String?> getGuestToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_guestTokenKey);
  }

  Future<String?> getGuestExpiresAt() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_expiresAtKey);
  }

  Future<void> saveActiveTicket(ActiveTicketSnapshot snapshot) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_activeTicketKey, snapshot.encode());
  }

  Future<ActiveTicketSnapshot?> getActiveTicket() async {
    final prefs = await SharedPreferences.getInstance();
    return ActiveTicketSnapshot.tryDecode(prefs.getString(_activeTicketKey));
  }

  Future<void> clearActiveTicket() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_activeTicketKey);
  }

  Future<void> saveOwnerToken(String accessToken) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_ownerTokenKey, accessToken);
  }

  Future<String?> getOwnerToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_ownerTokenKey);
  }

  Future<void> clearOwnerToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_ownerTokenKey);
  }
}
