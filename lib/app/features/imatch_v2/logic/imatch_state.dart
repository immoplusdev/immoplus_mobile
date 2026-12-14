import 'package:immoplus/app/features/imatch_v2/data/imatch_v2_models.dart';

enum ImatchStatus {
  initial,
  loadingConfig,
  collectingCriteria,
  loadingWave,
  ready,
  waveExhausted,
  empty,
  error,
}

class ImatchState {
  final ImatchStatus status;
  final JourneyConfigModel? config;
  final String? sessionId;
  final String? guestToken;
  final ImatchCriteria criteria;
  final List<ImatchCriteriaChip> criteriaChips;
  final String? waveId;
  final List<ImatchCardModel> cards;
  final int currentIndex;
  final int remainingConfirmedCount;
  final bool hasMoreConfirmedStock;
  final List<ImatchProposalModel> proposals;
  final int currentProposalIndex;
  final bool isSubmittingAction;
  final String? errorMessage;

  /// Holds de paiement par `listingId` pour afficher "Logement bloqué pour vous"
  /// et le compte à rebours lors du retour depuis la page paiement.
  final Map<String, ImatchPaymentResult> activeHolds;

  const ImatchState({
    this.status = ImatchStatus.initial,
    this.config,
    this.sessionId,
    this.guestToken,
    this.criteria = const ImatchCriteria(),
    this.criteriaChips = const [],
    this.waveId,
    this.cards = const [],
    this.currentIndex = 0,
    this.remainingConfirmedCount = 0,
    this.hasMoreConfirmedStock = false,
    this.proposals = const [],
    this.currentProposalIndex = 0,
    this.isSubmittingAction = false,
    this.errorMessage,
    this.activeHolds = const {},
  });

  bool get hasSession => sessionId != null && sessionId!.isNotEmpty;

  ImatchCardModel? get currentCard =>
      (currentIndex >= 0 && currentIndex < cards.length)
          ? cards[currentIndex]
          : null;

  ImatchCardModel? get nextCard =>
      (currentIndex + 1 >= 0 && currentIndex + 1 < cards.length)
          ? cards[currentIndex + 1]
          : null;

  ImatchCardModel? get thirdCard =>
      (currentIndex + 2 >= 0 && currentIndex + 2 < cards.length)
          ? cards[currentIndex + 2]
          : null;

  bool get isDeckFinished => cards.isNotEmpty && currentIndex >= cards.length;

  ImatchProposalModel? get currentProposal =>
      (currentProposalIndex >= 0 && currentProposalIndex < proposals.length)
          ? proposals[currentProposalIndex]
          : null;

  bool get hasMoreProposals => currentProposalIndex < proposals.length;

  ImatchPaymentResult? holdFor(String listingId) {
    final hold = activeHolds[listingId];
    if (hold != null && hold.hasActiveHold) return hold;
    return null;
  }

  ImatchState copyWith({
    ImatchStatus? status,
    JourneyConfigModel? config,
    String? sessionId,
    String? guestToken,
    ImatchCriteria? criteria,
    List<ImatchCriteriaChip>? criteriaChips,
    String? waveId,
    List<ImatchCardModel>? cards,
    int? currentIndex,
    int? remainingConfirmedCount,
    bool? hasMoreConfirmedStock,
    List<ImatchProposalModel>? proposals,
    int? currentProposalIndex,
    bool? isSubmittingAction,
    String? errorMessage,
    bool clearError = false,
    Map<String, ImatchPaymentResult>? activeHolds,
  }) {
    return ImatchState(
      status: status ?? this.status,
      config: config ?? this.config,
      sessionId: sessionId ?? this.sessionId,
      guestToken: guestToken ?? this.guestToken,
      criteria: criteria ?? this.criteria,
      criteriaChips: criteriaChips ?? this.criteriaChips,
      waveId: waveId ?? this.waveId,
      cards: cards ?? this.cards,
      currentIndex: currentIndex ?? this.currentIndex,
      remainingConfirmedCount:
          remainingConfirmedCount ?? this.remainingConfirmedCount,
      hasMoreConfirmedStock:
          hasMoreConfirmedStock ?? this.hasMoreConfirmedStock,
      proposals: proposals ?? this.proposals,
      currentProposalIndex: currentProposalIndex ?? this.currentProposalIndex,
      isSubmittingAction: isSubmittingAction ?? this.isSubmittingAction,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      activeHolds: activeHolds ?? this.activeHolds,
    );
  }
}
