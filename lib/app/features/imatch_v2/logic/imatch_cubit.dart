import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:immoplus/app/features/imatch_v2/data/imatch_session_store.dart';
import 'package:immoplus/app/features/imatch_v2/data/imatch_v2_models.dart';
import 'package:immoplus/app/features/imatch_v2/data/imatch_v2_repository.dart';
import 'package:immoplus/app/features/imatch_v2/logic/imatch_state.dart';
import 'package:immoplus/main.dart';

class ImatchCubit extends Cubit<ImatchState> {
  ImatchCubit({ImatchV2Repository? repository})
      : _repo = repository ?? ImatchV2Repository(),
        super(ImatchState(criteria: _defaultInitialCriteria()));

  final ImatchV2Repository _repo;

  static ImatchCriteria _defaultInitialCriteria() {
    final now = DateTime.now();
    final checkIn = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    final checkOut = checkIn.add(const Duration(days: 2));
    return ImatchCriteria(
      communeId: '8bb446ea-a507-11ef-8b44-0e595bc2ce41',
      address: "Cocody, Abidjan, Côte d'Ivoire",
      cityName: 'Cocody',
      latitude: 5.3599,
      longitude: -3.9868,
      checkIn: checkIn,
      checkOut: checkOut,
      guests: 2,
      budgetMin: 40000,
      budgetMax: 80000,
    );
  }

  /// Charge la config STAY + crée une session (ou réutilise l'existante).
  Future<void> prepareStayCriteria({bool forceNewSession = false}) async {
    emit(state.copyWith(status: ImatchStatus.loadingConfig, clearError: true));

    JourneyConfigModel config = state.config ?? JourneyConfigModel.fallbackStay();
    try {
      config = await _repo.getJourneyConfig(intent: 'STAY');
    } catch (e, stack) {
      talker.warning('ImatchV2 journey-config fallback used', e, stack);
    }

    String? sessionId = forceNewSession ? null : state.sessionId;
    String? guestToken = forceNewSession ? null : state.guestToken;

    if (sessionId == null || sessionId.isEmpty) {
      try {
        final session = await _repo.createSession();
        sessionId = session.sessionId;
        guestToken = session.guestToken;
      } catch (e, stack) {
        talker.error('ImatchV2 createSession failed', e, stack);
        emit(state.copyWith(
          status: ImatchStatus.error,
          config: config,
          errorMessage: 'Impossible de démarrer votre recherche. Réessayez.',
        ));
        return;
      }
    }

    emit(state.copyWith(
      status: ImatchStatus.collectingCriteria,
      config: config,
      sessionId: sessionId,
      guestToken: guestToken,
      clearError: true,
    ));
  }

  /// Met à jour les critères localement (avant le clic sur "Voir ce qui est libre").
  void updateLocalCriteria(ImatchCriteria criteria) {
    emit(state.copyWith(criteria: criteria, clearError: true));
  }

  /// Enregistre les critères (PATCH) puis charge le deck INITIAL (POST /waves).
  Future<bool> submitCriteriaAndLoadInitialWave({
    ImatchCriteria? overrideCriteria,
  }) async {
    final targetCriteria = overrideCriteria ?? state.criteria;
    emit(state.copyWith(
      status: ImatchStatus.loadingWave,
      criteria: targetCriteria,
      clearError: true,
    ));

    try {
      String? sessionId = state.sessionId;
      String? guestToken = state.guestToken;

      if (sessionId == null || sessionId.isEmpty) {
        final session = await _repo.createSession();
        sessionId = session.sessionId;
        guestToken = session.guestToken;
      }

      final patched = await _repo.patchCriteria(
        sessionId: sessionId,
        criteria: targetCriteria,
        guestToken: guestToken,
      );

      final wave = await _loadWaveWithFallback(
        sessionId: sessionId,
        source: 'INITIAL',
        guestToken: guestToken,
      );

      _emitWaveResult(
        sessionId: sessionId,
        guestToken: guestToken,
        criteria: targetCriteria,
        criteriaChips: patched.criteriaChips,
        wave: wave,
      );
      return true;
    } catch (e, stack) {
      talker.error('ImatchV2 submitCriteriaAndLoadInitialWave failed', e, stack);
      emit(state.copyWith(
        status: ImatchStatus.error,
        errorMessage: _extractErrorMessage(
          e,
          'Impossible de charger les résidences disponibles.',
        ),
      ));
      return false;
    }
  }

  /// Si `POST /waves` avec `source: INITIAL` renvoie `409 SESSION_STATE_CONFLICT`
  /// ("une vague existe déjà pour ces critères" / `nextAction: LOAD_NEXT_WAVE`),
  /// on bascule automatiquement sur `source: CONTINUE`.
  Future<ImatchWaveModel> _loadWaveWithFallback({
    required String sessionId,
    required String source,
    String? guestToken,
  }) async {
    try {
      return await _repo.loadWave(
        sessionId: sessionId,
        source: source,
        size: 10,
        guestToken: guestToken,
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 409 && source == 'INITIAL') {
        return _repo.loadWave(
          sessionId: sessionId,
          source: 'CONTINUE',
          size: 10,
          guestToken: guestToken,
        );
      }
      rethrow;
    }
  }

  String _extractErrorMessage(Object e, String fallback) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map) {
        final err = data['error'];
        if (err is Map && err['message'] != null) {
          return err['message'].toString();
        }
        if (data['message'] != null) {
          return data['message'].toString();
        }
      }
    }
    return fallback;
  }

  /// Met à jour un critère directement depuis la barre de chips du deck.
  Future<void> updateCriteriaFromDeck(ImatchCriteria updated) async {
    await submitCriteriaAndLoadInitialWave(overrideCriteria: updated);
  }

  /// Restaure la session stockée (`GET /v2/reverse-searches/sessions/:sessionId`).
  Future<bool> restoreStoredSessionIfAny() async {
    final storedSessionId = await ImatchSessionStore.getSessionId();
    final storedGuestToken = await ImatchSessionStore.getGuestToken();
    if (storedSessionId == null || storedSessionId.isEmpty) {
      return false;
    }

    emit(state.copyWith(status: ImatchStatus.loadingWave, clearError: true));
    try {
      // Charger la config en parallèle sans bloquer
      JourneyConfigModel config = state.config ?? JourneyConfigModel.fallbackStay();
      try {
        config = await _repo.getJourneyConfig(intent: 'STAY');
      } catch (_) {}

      final session = await _repo.getSession(
        storedSessionId,
        guestToken: storedGuestToken,
      );

      final activeWave = session.activeWave;
      final restoredCriteria = session.criteria.hasLocation
          ? session.criteria
          : state.criteria;

      if (activeWave != null && activeWave.cards.isNotEmpty) {
        emit(state.copyWith(
          status: ImatchStatus.ready,
          config: config,
          sessionId: session.sessionId,
          guestToken: session.guestToken ?? storedGuestToken,
          criteria: restoredCriteria,
          criteriaChips: session.criteriaChips,
          waveId: activeWave.waveId,
          cards: activeWave.cards,
          currentIndex: 0,
          remainingConfirmedCount: activeWave.remainingCount,
          hasMoreConfirmedStock: activeWave.hasMoreConfirmedStock,
          proposals: activeWave.proposals,
          currentProposalIndex: 0,
          clearError: true,
        ));
        return true;
      }

      // Si pas de vague active mais critères déjà saisis, tenter une vague CONTINUE/INITIAL
      if (restoredCriteria.isReadyToSubmit) {
        final initialSource = (session.nextAction == 'CONTINUE_WAVE' ||
                session.nextAction == 'LOAD_NEXT_WAVE')
            ? 'CONTINUE'
            : 'INITIAL';
        final wave = await _loadWaveWithFallback(
          sessionId: session.sessionId,
          source: initialSource,
          guestToken: session.guestToken ?? storedGuestToken,
        );
        emit(state.copyWith(config: config));
        _emitWaveResult(
          sessionId: session.sessionId,
          guestToken: session.guestToken ?? storedGuestToken,
          criteria: restoredCriteria,
          criteriaChips: session.criteriaChips,
          wave: wave,
        );
        return true;
      }

      emit(state.copyWith(
        status: ImatchStatus.collectingCriteria,
        config: config,
        sessionId: session.sessionId,
        guestToken: session.guestToken ?? storedGuestToken,
        criteria: restoredCriteria,
        clearError: true,
      ));
      return false;
    } catch (e, stack) {
      talker.warning('ImatchV2 restoreStoredSessionIfAny failed', e, stack);
      await ImatchSessionStore.clearSession();
      emit(state.copyWith(
        status: ImatchStatus.initial,
        clearError: true,
      ));
      return false;
    }
  }

  /// Charge la vague suivante (`CONTINUE` ou `EXPANDED_CRITERIA`).
  Future<void> loadNextWave({String source = 'CONTINUE'}) async {
    final sessionId = state.sessionId;
    if (sessionId == null || sessionId.isEmpty) return;

    emit(state.copyWith(status: ImatchStatus.loadingWave, clearError: true));
    try {
      final wave = await _repo.loadWave(
        sessionId: sessionId,
        source: source,
        size: 10,
        guestToken: state.guestToken,
      );
      _emitWaveResult(
        sessionId: sessionId,
        guestToken: state.guestToken,
        criteria: state.criteria,
        criteriaChips: state.criteriaChips,
        wave: wave,
      );
    } catch (e, stack) {
      talker.error('ImatchV2 loadNextWave($source) failed', e, stack);
      emit(state.copyWith(
        status: ImatchStatus.error,
        errorMessage: 'Impossible de charger le deck suivant.',
      ));
    }
  }

  /// Swipe gauche / bouton ✕ (`PASS`)
  Future<void> passCard(ImatchCardModel card, {String source = 'SWIPE'}) async {
    final sessionId = state.sessionId;
    final waveId = state.waveId;
    _advanceToNextCard();

    if (sessionId != null && waveId != null && waveId.isNotEmpty) {
      try {
        await _repo.sendCardDecision(
          sessionId: sessionId,
          waveId: waveId,
          listingId: card.listingId,
          decision: 'PASS',
          source: source,
          guestToken: state.guestToken,
        );
      } catch (e, stack) {
        talker.warning('ImatchV2 PASS decision error', e, stack);
      }
    }
  }

  /// Swipe droite / bouton ♡ (`LIKE`) — enregistre la sélection sans avancer
  /// tant que l'utilisateur est sur la sheet, ou avance si souhaité.
  Future<void> likeCard(ImatchCardModel card, {String source = 'SWIPE'}) async {
    final sessionId = state.sessionId;
    final waveId = state.waveId;
    if (sessionId != null && waveId != null && waveId.isNotEmpty) {
      try {
        await _repo.sendCardDecision(
          sessionId: sessionId,
          waveId: waveId,
          listingId: card.listingId,
          decision: 'LIKE',
          source: source,
          guestToken: state.guestToken,
        );
      } catch (e, stack) {
        talker.warning('ImatchV2 LIKE decision error', e, stack);
      }
    }
  }

  /// Appelé quand l'utilisateur clique "Continuez à explorer" depuis la sheet.
  void advanceAfterLikeSheet() {
    _advanceToNextCard();
  }

  void _advanceToNextCard() {
    final nextIdx = state.currentIndex + 1;
    final exhausted = nextIdx >= state.cards.length;
    emit(state.copyWith(
      currentIndex: nextIdx,
      status: exhausted ? ImatchStatus.waveExhausted : ImatchStatus.ready,
    ));
  }

  /// Sauvegarder / retirer une résidence (`POST` / `DELETE /save`).
  Future<void> toggleSaveCard(ImatchCardModel card) async {
    final sessionId = state.sessionId;
    if (sessionId == null || sessionId.isEmpty) return;

    final optimisticSaved = !card.isSaved;
    _updateCardSavedLocally(card.listingId, optimisticSaved);

    try {
      final result = optimisticSaved
          ? await _repo.saveCard(
              sessionId: sessionId,
              listingId: card.listingId,
              guestToken: state.guestToken,
            )
          : await _repo.unsaveCard(
              sessionId: sessionId,
              listingId: card.listingId,
              guestToken: state.guestToken,
            );
      _updateCardSavedLocally(card.listingId, result);
    } catch (e, stack) {
      talker.warning('ImatchV2 toggleSaveCard failed', e, stack);
      _updateCardSavedLocally(card.listingId, card.isSaved);
    }
  }

  void _updateCardSavedLocally(String listingId, bool isSaved) {
    final updatedCards = state.cards
        .map((c) => c.listingId == listingId ? c.copyWith(isSaved: isSaved) : c)
        .toList();
    emit(state.copyWith(cards: updatedCards));
  }

  /// Décision sur une proposition de date (`YES` ou `NO`).
  Future<bool> respondToProposal({
    required ImatchProposalModel proposal,
    required bool accept,
    String source = 'SWIPE',
  }) async {
    final sessionId = state.sessionId;
    if (sessionId == null || sessionId.isEmpty) return false;

    emit(state.copyWith(isSubmittingAction: true, clearError: true));
    try {
      final result = await _repo.sendProposalDecision(
        sessionId: sessionId,
        proposalId: proposal.proposalId,
        decision: accept ? 'YES' : 'NO',
        source: source,
        guestToken: state.guestToken,
      );

      if (!accept) {
        emit(state.copyWith(
          isSubmittingAction: false,
          currentProposalIndex: state.currentProposalIndex + 1,
        ));
        return false;
      }

      // Met à jour les critères locaux avec les nouvelles dates proposées
      final updatedCriteria = state.criteria.copyWith(
        checkIn: proposal.checkIn ?? state.criteria.checkIn,
        checkOut: proposal.checkOut ?? state.criteria.checkOut,
      );
      emit(state.copyWith(
        criteria: updatedCriteria,
        isSubmittingAction: false,
      ));

      if (result.nextAction == null ||
          result.nextAction == 'LOAD_WAVE' ||
          result.nextAction == 'EXPANDED_CRITERIA') {
        await loadNextWave(source: 'EXPANDED_CRITERIA');
      }
      return true;
    } catch (e, stack) {
      talker.error('ImatchV2 respondToProposal failed', e, stack);
      emit(state.copyWith(
        isSubmittingAction: false,
        errorMessage: 'Impossible de traiter cette proposition.',
      ));
      return false;
    }
  }

  /// Stocke le résultat de `/payment` (notamment `paymentExpiresAt`) pour le
  /// bandeau "Logement bloqué pour vous" si l'utilisateur revient en arrière.
  void recordPaymentHold(String listingId, ImatchPaymentResult result) {
    final updated = Map<String, ImatchPaymentResult>.from(state.activeHolds);
    updated[listingId] = result;
    emit(state.copyWith(activeHolds: updated));
  }

  void _emitWaveResult({
    required String sessionId,
    required String? guestToken,
    required ImatchCriteria criteria,
    required List<ImatchCriteriaChip> criteriaChips,
    required ImatchWaveModel wave,
  }) {
    final nextStatus = wave.cards.isNotEmpty
        ? ImatchStatus.ready
        : (wave.proposals.isNotEmpty
            ? ImatchStatus.waveExhausted
            : ImatchStatus.empty);

    emit(state.copyWith(
      status: nextStatus,
      sessionId: sessionId,
      guestToken: guestToken,
      criteria: criteria,
      criteriaChips: criteriaChips,
      waveId: wave.waveId,
      cards: wave.cards,
      currentIndex: 0,
      remainingConfirmedCount: wave.remainingCount,
      hasMoreConfirmedStock: wave.hasMoreConfirmedStock,
      proposals: wave.proposals,
      currentProposalIndex: 0,
      clearError: true,
    ));
  }
}
