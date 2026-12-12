import 'json_helpers.dart';

class GuestSession {
  const GuestSession({
    required this.sessionId,
    required this.guestToken,
    required this.expiresAt,
  });

  final String sessionId;
  final String guestToken;
  final String expiresAt;

  factory GuestSession.fromJson(Map<String, dynamic> json) {
    return GuestSession(
      sessionId: asString(json['sessionId']) ?? '',
      guestToken: asString(json['guestToken']) ?? '',
      expiresAt: asString(json['expiresAt']) ?? '',
    );
  }

  static bool isExpiredAt(String? expiresAt, {DateTime? now}) {
    if (expiresAt == null || expiresAt.isEmpty) return false;
    final current = now ?? DateTime.now();
    DateTime? expiry = DateTime.tryParse(expiresAt);
    if (expiry == null) {
      final numeric = int.tryParse(expiresAt);
      if (numeric == null) return false;
      final millis = numeric < 100000000000 ? numeric * 1000 : numeric;
      expiry = DateTime.fromMillisecondsSinceEpoch(millis);
    }
    return !expiry.isAfter(current.add(const Duration(seconds: 60)));
  }
}
