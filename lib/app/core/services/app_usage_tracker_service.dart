import 'dart:async';
import 'dart:developer';

import 'package:flutter/widgets.dart';
import 'package:immoplus/app/core/config/injection.dart';
import 'package:immoplus/app/core/network/utils/session_manager.dart';
import 'package:immoplus/app/data/models/app_usage/app_session_models.dart';
import 'package:immoplus/app/data/repositories/app_usage_repository.dart';
import 'package:uuid/uuid.dart';

/// Service de suivi du temps passé au premier plan dans l'application CLIENT.
///
/// - Démarre une session (`POST /me/app-sessions`) avec un nouvel UUID au
///   passage au premier plan (et à la connexion).
/// - Envoie un heartbeat toutes les 60 secondes uniquement au premier plan.
/// - Si le serveur renvoie `state == ENDED`, redémarre automatiquement une
///   nouvelle session avec un nouvel UUID.
/// - Termine la session (`POST /me/app-sessions/{sessionId}/end`) au passage
///   en arrière-plan ou à la déconnexion.
class AppUsageTrackerService with WidgetsBindingObserver {
  AppUsageTrackerService._({
    required AppUsageRepository repository,
    required Future<bool> Function() isAuthenticated,
    required String Function() uuidGenerator,
  })  : _repository = repository,
        _isAuthenticated = isAuthenticated,
        _uuidGenerator = uuidGenerator,
        app = appIdentifier,
        heartbeatInterval = defaultHeartbeatInterval;

  @visibleForTesting
  AppUsageTrackerService.testable({
    required AppUsageRepository repository,
    required Future<bool> Function() isAuthenticated,
    required String Function() uuidGenerator,
    this.app = appIdentifier,
    this.heartbeatInterval = defaultHeartbeatInterval,
  })  : _repository = repository,
        _isAuthenticated = isAuthenticated,
        _uuidGenerator = uuidGenerator;

  static const AppUsageApp appIdentifier = AppUsageApp.client;
  static const Duration defaultHeartbeatInterval = Duration(seconds: 60);

  static final AppUsageTrackerService instance = AppUsageTrackerService._(
    repository: AppUsageRepository(),
    isAuthenticated: _defaultIsAuthenticated,
    uuidGenerator: const Uuid().v4,
  );

  static Future<bool> _defaultIsAuthenticated() async {
    try {
      final user = await getIt<SessionManager>().getCurrentUser();
      return user?.accessToken != null && user!.accessToken!.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  final AppUsageRepository _repository;
  final Future<bool> Function() _isAuthenticated;
  final String Function() _uuidGenerator;
  final AppUsageApp app;
  final Duration heartbeatInterval;

  String? _currentSessionId;
  Timer? _heartbeatTimer;
  bool _isForeground = true;
  bool _isStarting = false;
  bool _isSendingHeartbeat = false;
  bool _isObservingLifecycle = false;

  @visibleForTesting
  String? get currentSessionId => _currentSessionId;

  @visibleForTesting
  bool get hasActiveHeartbeat => _heartbeatTimer?.isActive ?? false;

  /// Enregistre l'observateur de cycle de vie et démarre une session si
  /// l'utilisateur est déjà connecté au lancement.
  void init() {
    if (!_isObservingLifecycle) {
      WidgetsBinding.instance.addObserver(this);
      _isObservingLifecycle = true;
    }
    unawaited(onForeground());
  }

  /// Nettoie l'observateur et arrête le timer de heartbeat.
  void dispose() {
    if (_isObservingLifecycle) {
      WidgetsBinding.instance.removeObserver(this);
      _isObservingLifecycle = false;
    }
    _stopHeartbeatTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(onForeground());
        break;
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        unawaited(onBackground());
        break;
      case AppLifecycleState.inactive:
        // Transitions courtes (FaceID, centre de contrôle, boîte système) :
        // on n'interrompt pas la session tant que l'app n'est pas en arrière-plan.
        break;
    }
  }

  /// À appeler lorsque l'utilisateur vient de se connecter / s'inscrire.
  Future<void> onUserAuthenticated() async {
    if (!_isForeground) return;
    if (_currentSessionId != null && hasActiveHeartbeat) return;
    await _startNewSession();
  }

  /// À appeler AVANT de vider le JWT lors de la déconnexion.
  Future<void> onUserLogout() async {
    await endCurrentSession();
  }

  /// Démarre une session et le heartbeat si l'utilisateur est authentifié.
  Future<void> onForeground() async {
    _isForeground = true;
    if (_currentSessionId != null && hasActiveHeartbeat) return;
    if (!await _isAuthenticated()) return;
    await _startNewSession();
  }

  /// Arrête le heartbeat et termine la session en cours.
  Future<void> onBackground() async {
    _isForeground = false;
    await endCurrentSession();
  }

  /// Termine explicitement la session active s'il y en a une.
  Future<void> endCurrentSession() async {
    _stopHeartbeatTimer();
    final sessionId = _currentSessionId;
    _currentSessionId = null;

    if (sessionId == null) return;
    if (!await _isAuthenticated()) return;

    try {
      await _repository.endSession(sessionId: sessionId);
    } catch (e) {
      log('AppUsageTrackerService: endSession failed: $e', name: 'APP_USAGE');
    }
  }

  Future<void> _startNewSession({bool allowRetryOnEnded = true}) async {
    if (_isStarting) return;
    _isStarting = true;

    try {
      if (!await _isAuthenticated()) return;

      final sessionId = _uuidGenerator();
      final session = await _repository.startSession(
        sessionId: sessionId,
        app: app,
      );

      // Si l'app est passée en arrière-plan pendant l'appel réseau, on ferme
      // immédiatement la session nouvellement ouverte.
      if (!_isForeground) {
        if (!session.isEnded) {
          try {
            await _repository.endSession(sessionId: session.sessionId);
          } catch (_) {}
        }
        return;
      }

      if (session.isEnded) {
        _currentSessionId = null;
        _stopHeartbeatTimer();
        if (allowRetryOnEnded) {
          _isStarting = false;
          await _startNewSession(allowRetryOnEnded: false);
        }
        return;
      }

      _currentSessionId =
          session.sessionId.isNotEmpty ? session.sessionId : sessionId;
      _startHeartbeatTimer();
    } catch (e) {
      log('AppUsageTrackerService: startSession failed: $e', name: 'APP_USAGE');
    } finally {
      _isStarting = false;
    }
  }

  void _startHeartbeatTimer() {
    _stopHeartbeatTimer();
    if (!_isForeground || _currentSessionId == null) return;
    _heartbeatTimer = Timer.periodic(
      heartbeatInterval,
      (_) => unawaited(sendHeartbeat()),
    );
  }

  void _stopHeartbeatTimer() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  /// Envoie un signal de heartbeat pour la session courante.
  /// Si le serveur répond `state == ENDED`, démarre une nouvelle session.
  @visibleForTesting
  Future<void> sendHeartbeat() async {
    if (!_isForeground || _isSendingHeartbeat) return;
    final sessionId = _currentSessionId;
    if (sessionId == null) {
      _stopHeartbeatTimer();
      return;
    }
    if (!await _isAuthenticated()) {
      _currentSessionId = null;
      _stopHeartbeatTimer();
      return;
    }

    _isSendingHeartbeat = true;
    try {
      final session = await _repository.heartbeat(sessionId: sessionId);
      if (session.isEnded) {
        _currentSessionId = null;
        _stopHeartbeatTimer();
        if (_isForeground) {
          await _startNewSession();
        }
      }
    } catch (e) {
      log('AppUsageTrackerService: heartbeat failed: $e', name: 'APP_USAGE');
    } finally {
      _isSendingHeartbeat = false;
    }
  }
}
