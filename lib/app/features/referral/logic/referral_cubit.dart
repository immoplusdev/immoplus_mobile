import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:immoplus/app/features/referral/data/referral_models.dart';
import 'package:immoplus/app/features/referral/data/referral_repository.dart';

enum ReferralStatus { initial, loading, loaded, error }

class ReferralState {
  const ReferralState({
    this.status = ReferralStatus.initial,
    this.codeModel,
    this.rewards = ReferralRewardsModel.empty,
    this.errorMessage,
  });

  final ReferralStatus status;
  final ReferralCodeModel? codeModel;
  final ReferralRewardsModel rewards;
  final String? errorMessage;

  bool get isLoading => status == ReferralStatus.loading;

  ReferralState copyWith({
    ReferralStatus? status,
    ReferralCodeModel? codeModel,
    ReferralRewardsModel? rewards,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ReferralState(
      status: status ?? this.status,
      codeModel: codeModel ?? this.codeModel,
      rewards: rewards ?? this.rewards,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class ReferralCubit extends Cubit<ReferralState> {
  ReferralCubit({ReferralRepository? repository})
      : _repository = repository ?? ReferralRepository(),
        super(const ReferralState());

  final ReferralRepository _repository;

  Future<void> load() async {
    emit(state.copyWith(status: ReferralStatus.loading, clearError: true));
    try {
      final codeFuture = _repository.getMyCode();
      final rewardsFuture = _repository
          .getMyRewards(page: 1, limit: 20)
          .catchError((_) => ReferralRewardsModel.empty);

      final results = await Future.wait<Object>([codeFuture, rewardsFuture]);
      final codeModel = results[0] as ReferralCodeModel;
      final rewards = results[1] as ReferralRewardsModel;

      emit(state.copyWith(
        status: ReferralStatus.loaded,
        codeModel: codeModel,
        rewards: rewards,
        clearError: true,
      ));
    } catch (_) {
      emit(state.copyWith(
        status: ReferralStatus.error,
        errorMessage:
            'Impossible de charger votre code de parrainage. Veuillez réessayer.',
      ));
    }
  }
}
