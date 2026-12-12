/// Application source envoyée aux endpoints `/me/app-sessions` et `/me/app-usage`.
enum AppUsageApp {
  client('client'),
  pro('pro');

  final String value;
  const AppUsageApp(this.value);

  static AppUsageApp fromValue(String? value) {
    if (value?.toLowerCase() == 'pro') return AppUsageApp.pro;
    return AppUsageApp.client;
  }
}

/// État d'une session d'utilisation renvoyé par l'API.
enum AppSessionState {
  active('ACTIVE'),
  ended('ENDED');

  final String value;
  const AppSessionState(this.value);

  static AppSessionState fromValue(String? value) {
    if (value?.toUpperCase() == 'ENDED') return AppSessionState.ended;
    return AppSessionState.active;
  }
}

/// Réponse des endpoints `POST /me/app-sessions`,
/// `POST /me/app-sessions/{sessionId}/heartbeat` et
/// `POST /me/app-sessions/{sessionId}/end`.
class AppSessionModel {
  const AppSessionModel({
    required this.sessionId,
    required this.app,
    this.startedAt,
    this.lastActivityAt,
    this.endedAt,
    required this.activeSeconds,
    required this.state,
  });

  final String sessionId;
  final AppUsageApp app;
  final DateTime? startedAt;
  final DateTime? lastActivityAt;
  final DateTime? endedAt;
  final int activeSeconds;
  final AppSessionState state;

  bool get isEnded => state == AppSessionState.ended;

  factory AppSessionModel.fromJson(Map<String, dynamic> json) {
    final source = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : json;

    return AppSessionModel(
      sessionId: source['sessionId'] as String? ?? '',
      app: AppUsageApp.fromValue(source['app'] as String?),
      startedAt: _parseDate(source['startedAt']),
      lastActivityAt: _parseDate(source['lastActivityAt']),
      endedAt: _parseDate(source['endedAt']),
      activeSeconds: (source['activeSeconds'] as num?)?.toInt() ?? 0,
      state: AppSessionState.fromValue(source['state'] as String?),
    );
  }
}

/// Temps actif agrégé pour une journée UTC et une application.
class AppUsageDayModel {
  const AppUsageDayModel({
    required this.app,
    required this.day,
    required this.activeSeconds,
  });

  final AppUsageApp app;
  final String day;
  final int activeSeconds;

  factory AppUsageDayModel.fromJson(Map<String, dynamic> json) {
    return AppUsageDayModel(
      app: AppUsageApp.fromValue(json['app'] as String?),
      day: json['day'] as String? ?? '',
      activeSeconds: (json['activeSeconds'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Réponse de `GET /me/app-usage`.
class AppUsageModel {
  const AppUsageModel({
    required this.from,
    required this.to,
    required this.totalActiveSeconds,
    required this.sessionsStarted,
    required this.days,
  });

  final String from;
  final String to;
  final int totalActiveSeconds;
  final int sessionsStarted;
  final List<AppUsageDayModel> days;

  factory AppUsageModel.fromJson(Map<String, dynamic> json) {
    final source = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : json;

    final rawDays = source['days'] as List<dynamic>? ?? const [];

    return AppUsageModel(
      from: source['from'] as String? ?? '',
      to: source['to'] as String? ?? '',
      totalActiveSeconds: (source['totalActiveSeconds'] as num?)?.toInt() ?? 0,
      sessionsStarted: (source['sessionsStarted'] as num?)?.toInt() ?? 0,
      days: rawDays
          .whereType<Map>()
          .map((e) => AppUsageDayModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

DateTime? _parseDate(Object? raw) {
  if (raw is String && raw.isNotEmpty) {
    return DateTime.tryParse(raw);
  }
  return null;
}
