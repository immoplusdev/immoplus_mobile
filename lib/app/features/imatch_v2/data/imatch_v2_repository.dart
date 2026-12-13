import 'package:dio/dio.dart';
import 'package:immoplus/app/core/config/injection.dart';
import 'package:immoplus/app/features/imatch_v2/data/imatch_session_store.dart';
import 'package:immoplus/app/features/imatch_v2/data/imatch_uuid.dart';
import 'package:immoplus/app/features/imatch_v2/data/imatch_v2_models.dart';

/// Repository API pour la Recherche Inverse V2 (parcours STAY).
///
/// Règles respectées :
/// - Toutes les mutations envoient `Idempotency-Key: <UUID>`.
/// - Le header `X-Guest-Token` est transmis dès qu'un token invité est stocké.
/// - Le JWT est automatiquement injecté par l'intercepteur Dio si l'utilisateur
///   est connecté (obligatoire pour `initPayment`).
class ImatchV2Repository {
  ImatchV2Repository({Dio? dio}) : _dio = dio ?? getIt<Dio>();

  final Dio _dio;
  static const String _base = '/v2/reverse-searches';

  // TODO: Activer uniquement quand api-dev autorise testMode (sinon 400)
  static const bool kEnableWaveTestMode = false;
  // Scénarios disponibles : 'NEXT_DAY_OPTIONS' (deck fictif + propositions J+1..J+7)
  // ou 'ALWAYS_HAS_RESULTS' (10 résidences fictives)
  static const String kWaveTestScenario = 'NEXT_DAY_OPTIONS';
  static int _testWaveCounter = 1;

  Future<Options> _headers({
    required bool isMutation,
    String? guestToken,
    String? idempotencyKey,
  }) async {
    final token = guestToken ?? await ImatchSessionStore.getGuestToken();
    final map = <String, dynamic>{
      if (isMutation) 'Idempotency-Key': idempotencyKey ?? ImatchUuid.v4(),
      if (token != null && token.isNotEmpty) 'X-Guest-Token': token,
    };
    return Options(headers: map);
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return const {};
  }

  /// 1. Charger la configuration STAY
  Future<JourneyConfigModel> getJourneyConfig({String intent = 'STAY'}) async {
    final res = await _dio.get(
      '$_base/journey-config',
      queryParameters: {'intent': intent},
    );
    return JourneyConfigModel.fromJson(_asMap(res.data));
  }

  /// 2. Créer une session de recherche
  Future<ImatchSessionModel> createSession({
    String source = 'MOBILE_APP',
    String locale = 'fr-CI',
  }) async {
    final res = await _dio.post(
      '$_base/sessions',
      data: {'source': source, 'locale': locale},
      options: await _headers(isMutation: true),
    );
    final session = ImatchSessionModel.fromJson(_asMap(res.data));
    if (session.sessionId.isNotEmpty) {
      await ImatchSessionStore.saveSession(
        sessionId: session.sessionId,
        guestToken: session.guestToken,
        intent: 'STAY',
      );
    }
    return session;
  }

  /// 3. Reprendre une session existante
  Future<ImatchSessionModel> getSession(
    String sessionId, {
    String? guestToken,
  }) async {
    final cityName = await ImatchSessionStore.getCityName();
    final res = await _dio.get(
      '$_base/sessions/$sessionId',
      options: await _headers(isMutation: false, guestToken: guestToken),
    );
    return ImatchSessionModel.fromJson(
      _asMap(res.data),
      fallbackCityName: cityName,
    );
  }

  /// 4. Enregistrer / mettre à jour les critères STAY
  Future<ImatchSessionModel> patchCriteria({
    required String sessionId,
    required ImatchCriteria criteria,
    String? guestToken,
  }) async {
    await ImatchSessionStore.saveCityName(
        criteria.cityName ?? criteria.displayCity);
    final res = await _dio.patch(
      '$_base/sessions/$sessionId/criteria',
      data: criteria.toPatchPayload(),
      options: await _headers(isMutation: true, guestToken: guestToken),
    );
    return ImatchSessionModel.fromJson(
      _asMap(res.data),
      fallbackCityName: criteria.cityName ?? criteria.displayCity,
    );
  }

  /// 5. Charger une vague (`INITIAL`, `CONTINUE`, `EXPANDED_CRITERIA`)
  Future<ImatchWaveModel> loadWave({
    required String sessionId,
    required String source,
    int size = 10,
    String? guestToken,
  }) async {
    if (source == 'INITIAL') {
      _testWaveCounter = 1;
    } else if (kEnableWaveTestMode) {
      _testWaveCounter++;
    }

    final payload = <String, dynamic>{
      'source': source,
      'size': size,
      // TODO: Retirer testMode / testScenario / testWaveNumber avant mise en production
      if (kEnableWaveTestMode) ...{
        'testMode': true,
        'testScenario': kWaveTestScenario,
        'testWaveNumber': _testWaveCounter,
      },
    };

    final res = await _dio.post(
      '$_base/sessions/$sessionId/waves',
      data: payload,
      options: await _headers(isMutation: true, guestToken: guestToken),
    );
    return ImatchWaveModel.fromJson(_asMap(res.data));
  }

  /// 6. Décision sur une carte (`PASS` ou `LIKE`)
  Future<void> sendCardDecision({
    required String sessionId,
    required String waveId,
    required String listingId,
    required String decision, // PASS | LIKE
    String source = 'SWIPE',
    String? guestToken,
  }) async {
    final actionId = ImatchUuid.v4();
    await _dio.post(
      '$_base/sessions/$sessionId/waves/$waveId/cards/$listingId/decision',
      data: {
        'decision': decision,
        'source': source,
        'clientActionId': actionId,
      },
      options: await _headers(
        isMutation: true,
        guestToken: guestToken,
        idempotencyKey: actionId,
      ),
    );
  }

  /// 7. Enregistrer une résidence pour plus tard
  Future<bool> saveCard({
    required String sessionId,
    required String listingId,
    String? guestToken,
  }) async {
    final res = await _dio.post(
      '$_base/sessions/$sessionId/cards/$listingId/save',
      options: await _headers(isMutation: true, guestToken: guestToken),
    );
    final map = _asMap(res.data);
    final data = map['data'] is Map ? _asMap(map['data']) : map;
    return data['isSaved'] as bool? ?? true;
  }

  /// 8. Retirer une résidence enregistrée
  Future<bool> unsaveCard({
    required String sessionId,
    required String listingId,
    String? guestToken,
  }) async {
    final res = await _dio.delete(
      '$_base/sessions/$sessionId/cards/$listingId/save',
      options: await _headers(isMutation: true, guestToken: guestToken),
    );
    final map = _asMap(res.data);
    final data = map['data'] is Map ? _asMap(map['data']) : map;
    return data['isSaved'] as bool? ?? false;
  }

  /// 9. Démarrer le paiement (JWT obligatoire + Idempotency-Key)
  /// Le montant n'est jamais envoyé par le mobile.
  Future<ImatchPaymentResult> initPayment({
    required String sessionId,
    required String listingId,
    required String paymentMethod,
    String? guestToken,
  }) async {
    final actionId = ImatchUuid.v4();
    final res = await _dio.post(
      '$_base/sessions/$sessionId/cards/$listingId/payment',
      data: {
        'paymentMethod': paymentMethod,
        'clientActionId': actionId,
      },
      options: await _headers(
        isMutation: true,
        guestToken: guestToken,
        idempotencyKey: actionId,
      ),
    );
    return ImatchPaymentResult.fromJson(_asMap(res.data));
  }

  /// 10. Décision sur une proposition de date (`YES` ou `NO`)
  Future<ImatchProposalDecisionResult> sendProposalDecision({
    required String sessionId,
    required String proposalId,
    required String decision, // YES | NO
    String source = 'SWIPE',
    String? guestToken,
  }) async {
    final actionId = ImatchUuid.v4();
    final res = await _dio.post(
      '$_base/sessions/$sessionId/proposals/$proposalId/decision',
      data: {
        'decision': decision,
        'source': source,
        'clientActionId': actionId,
      },
      options: await _headers(
        isMutation: true,
        guestToken: guestToken,
        idempotencyKey: actionId,
      ),
    );
    return ImatchProposalDecisionResult.fromJson(_asMap(res.data));
  }
}
