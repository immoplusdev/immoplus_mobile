import 'package:dio/dio.dart';
import 'package:immoplus/app/core/config/injection.dart';
import 'package:immoplus/app/features/referral/data/referral_models.dart';

/// Repository API pour le parrainage client (`/v2/referrals/...`).
class ReferralRepository {
  ReferralRepository({Dio? dio}) : _dio = dio ?? getIt<Dio>();

  final Dio _dio;
  static const String _base = '/v2/referrals';

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return const {};
  }

  /// Obtenir (ou créer automatiquement) le code de parrainage du client connecté.
  /// JWT client requis (injecté automatiquement par Dio).
  Future<ReferralCodeModel> getMyCode() async {
    final res = await _dio.get('$_base/me/code');
    return ReferralCodeModel.fromJson(_asMap(res.data));
  }

  /// Lister les récompenses acquises par le client en tant que parrain.
  /// JWT client requis.
  Future<ReferralRewardsModel> getMyRewards({
    int page = 1,
    int limit = 20,
  }) async {
    final res = await _dio.get(
      '$_base/me/rewards',
      queryParameters: {
        'page': page,
        'limit': limit,
      },
    );
    return ReferralRewardsModel.fromJson(_asMap(res.data));
  }

  /// Valider un code de parrainage client et calculer la remise indicative.
  /// Route publique (ne requiert pas de JWT).
  ///
  /// Payload réel : `{ "code": "...", "reservationAmount": 190000 }`.
  Future<ReferralValidationResult> validateCode({
    required String code,
    required int reservationAmount,
  }) async {
    final normalizedCode = code.trim().toUpperCase();
    if (normalizedCode.isEmpty) {
      return ReferralValidationResult.invalid(reason: 'EMPTY_CODE');
    }

    try {
      final res = await _dio.post(
        '$_base/validate',
        data: {
          'code': normalizedCode,
          'reservationAmount': reservationAmount,
        },
      );
      return ReferralValidationResult.fromJson(_asMap(res.data));
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode;
      if (statusCode == 400 || statusCode == 404 || statusCode == 422) {
        final map = _asMap(e.response?.data);
        if (map.isNotEmpty) {
          final parsed = ReferralValidationResult.fromJson(map);
          if (!parsed.valid) return parsed;
        }
        return ReferralValidationResult.invalid(
          code: normalizedCode,
          reason: map['reason']?.toString() ??
              map['message']?.toString() ??
              'CODE_INVALID',
        );
      }
      rethrow;
    }
  }
}
