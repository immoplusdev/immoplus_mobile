import 'dart:developer';

import 'package:dio/dio.dart';
import 'package:immoplus/app/core/config/injection.dart';
import 'package:immoplus/app/core/error/app_error_mapper.dart';
import 'package:immoplus/app/data/models/app_usage/app_session_models.dart';

/// Repository gérant les endpoints de suivi du temps passé dans l'application.
/// L'utilisateur est identifié automatiquement via le header `Authorization: Bearer <JWT>`.
class AppUsageRepository {
  AppUsageRepository({Dio? dio}) : _dio = dio;

  final Dio? _dio;

  Dio get _client => _dio ?? getIt<Dio>();

  static final Options _silentOptions = Options(
    extra: const {AppErrorMapper.silentKey: true},
  );

  /// `POST /me/app-sessions` — Démarre une session (ou reprend idempotemment
  /// avec le même UUID).
  Future<AppSessionModel> startSession({
    required String sessionId,
    required AppUsageApp app,
  }) async {
    try {
      final response = await _client.post<Map<String, dynamic>>(
        '/me/app-sessions',
        data: {
          'sessionId': sessionId,
          'app': app.value,
        },
        options: _silentOptions,
      );
      return AppSessionModel.fromJson(
        response.data ?? const <String, dynamic>{},
      );
    } on DioException catch (e) {
      log('DioError startSession: ${e.message}', name: 'APP_USAGE');
      throw AppErrorMapper.from(e);
    } catch (e) {
      log('Error startSession: $e', name: 'APP_USAGE');
      throw AppErrorMapper.from(e);
    }
  }

  /// `POST /me/app-sessions/{sessionId}/heartbeat` — Confirme la présence au
  /// premier plan toutes les 60 secondes.
  Future<AppSessionModel> heartbeat({
    required String sessionId,
  }) async {
    try {
      final response = await _client.post<Map<String, dynamic>>(
        '/me/app-sessions/$sessionId/heartbeat',
        data: const <String, dynamic>{},
        options: _silentOptions,
      );
      return AppSessionModel.fromJson(
        response.data ?? const <String, dynamic>{},
      );
    } on DioException catch (e) {
      log('DioError heartbeat: ${e.message}', name: 'APP_USAGE');
      throw AppErrorMapper.from(e);
    } catch (e) {
      log('Error heartbeat: $e', name: 'APP_USAGE');
      throw AppErrorMapper.from(e);
    }
  }

  /// `POST /me/app-sessions/{sessionId}/end` — Termine la session en cours
  /// (passage en arrière-plan ou déconnexion).
  Future<AppSessionModel> endSession({
    required String sessionId,
  }) async {
    try {
      final response = await _client.post<Map<String, dynamic>>(
        '/me/app-sessions/$sessionId/end',
        data: const <String, dynamic>{},
        options: _silentOptions,
      );
      return AppSessionModel.fromJson(
        response.data ?? const <String, dynamic>{},
      );
    } on DioException catch (e) {
      log('DioError endSession: ${e.message}', name: 'APP_USAGE');
      throw AppErrorMapper.from(e);
    } catch (e) {
      log('Error endSession: $e', name: 'APP_USAGE');
      throw AppErrorMapper.from(e);
    }
  }

  /// `GET /me/app-usage?from=YYYY-MM-DD&to=YYYY-MM-DD` — Lit le temps
  /// d'utilisation du compte connecté sur la période (max 366 jours).
  Future<AppUsageModel> getAppUsage({
    required String from,
    required String to,
  }) async {
    try {
      final response = await _client.get<Map<String, dynamic>>(
        '/me/app-usage',
        queryParameters: {
          'from': from,
          'to': to,
        },
      );
      return AppUsageModel.fromJson(
        response.data ?? const <String, dynamic>{},
      );
    } on DioException catch (e) {
      log('DioError getAppUsage: ${e.message}', name: 'APP_USAGE');
      throw AppErrorMapper.from(e);
    } catch (e) {
      log('Error getAppUsage: $e', name: 'APP_USAGE');
      throw AppErrorMapper.from(e);
    }
  }
}
