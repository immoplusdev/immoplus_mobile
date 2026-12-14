import 'package:shared_preferences/shared_preferences.dart';

/// Persistance légère de la session Imatch V2 (mode invité + reprise).
class ImatchSessionStore {
  static const _kSessionId = 'imatch_v2_session_id';
  static const _kGuestToken = 'imatch_v2_guest_token';
  static const _kCityName = 'imatch_v2_city_name';
  static const _kIntent = 'imatch_v2_intent';

  static Future<void> saveSession({
    required String sessionId,
    String? guestToken,
    String? intent,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSessionId, sessionId);
    if (guestToken != null && guestToken.isNotEmpty) {
      await prefs.setString(_kGuestToken, guestToken);
    }
    if (intent != null && intent.isNotEmpty) {
      await prefs.setString(_kIntent, intent);
    }
  }

  static Future<void> saveCityName(String? cityName) async {
    final prefs = await SharedPreferences.getInstance();
    if (cityName == null || cityName.trim().isEmpty) {
      await prefs.remove(_kCityName);
    } else {
      await prefs.setString(_kCityName, cityName.trim());
    }
  }

  static Future<String?> getSessionId() async {
    final prefs = await SharedPreferences.getInstance();
    final v = prefs.getString(_kSessionId);
    return (v == null || v.isEmpty) ? null : v;
  }

  static Future<String?> getGuestToken() async {
    final prefs = await SharedPreferences.getInstance();
    final v = prefs.getString(_kGuestToken);
    return (v == null || v.isEmpty) ? null : v;
  }

  static Future<String?> getCityName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kCityName);
  }

  static Future<String> getIntent() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kIntent) ?? 'STAY';
  }

  static Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kSessionId);
    await prefs.remove(_kGuestToken);
    await prefs.remove(_kCityName);
  }
}
