import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:go_router/go_router.dart';
import 'package:immoplus/app/constants/constantes.dart';
import 'package:immoplus/app/design_system/design_system.dart';
import 'package:immoplus/app/features/imatch_v2/data/imatch_v2_models.dart';
import 'package:immoplus/app/features/imatch_v2/logic/imatch_cubit.dart';
import 'package:immoplus/app/features/imatch_v2/logic/imatch_state.dart';
import 'package:immoplus/app/features/imatch_v2/pages/imatch_deck_page.dart';
import 'package:immoplus/app/features/imatch_v2/widgets/fields/imatch_dynamic_field_helper.dart';
import 'package:immoplus/app/logic/bloc/navigation_cubit.dart';

/// Écran de saisie dynamique des critères STAY (Imatch V2).
/// Fidèle à la maquette Figma (`< Réserver une résidence`, phrase interactive,
/// bouton "Voir ce qui est libre" + texte de réassurance).
class ImatchCriteriaPage extends StatefulWidget {
  const ImatchCriteriaPage({super.key, this.forceNewSession = false});

  static const String routePath = '/imatch/criteria';
  static const String name = 'imatch_criteria';

  final bool forceNewSession;

  @override
  State<ImatchCriteriaPage> createState() => _ImatchCriteriaPageState();
}

class _ImatchCriteriaPageState extends State<ImatchCriteriaPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context
          .read<ImatchCubit>()
          .prepareStayCriteria(forceNewSession: widget.forceNewSession);
    });
  }

  Future<void> _onTapField(JourneyFieldConfig field, ImatchCriteria current) async {
    final updated = await ImatchDynamicFieldHelper.openFieldSheet(
      context: context,
      field: field,
      current: current,
    );
    if (updated != null && mounted) {
      context.read<ImatchCubit>().updateLocalCriteria(updated);
    }
  }

  Future<void> _onSubmit(ImatchState state) async {
    if (!state.criteria.hasLocation) {
      EasyLoading.showToast('Veuillez choisir une commune ou une ville.');
      return;
    }
    if (!state.criteria.hasDates) {
      EasyLoading.showToast('Veuillez choisir vos dates de séjour.');
      return;
    }

    final ok =
        await context.read<ImatchCubit>().submitCriteriaAndLoadInitialWave();
    if (!mounted) return;
    if (ok) {
      context.read<NavigationCubit>().switchPage(PageState.forMe);
      context.go(ImatchDeckPage.routePath);
    } else {
      EasyLoading.showToast(
        context.read<ImatchCubit>().state.errorMessage ??
            'Une erreur est survenue.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              size: 19, color: AppColors.black),
          onPressed: () => context.pop(),
        ),
        titleSpacing: 0,
        title: Text(
          'Réserver une résidence',
          style: AppTypography.font(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: AppColors.black,
          ),
        ),
      ),
      body: BlocBuilder<ImatchCubit, ImatchState>(
        builder: (context, state) {
          final config = state.config ?? JourneyConfigModel.fallbackStay();
          final criteria = state.criteria;
          final isLoading = state.status == ImatchStatus.loadingConfig ||
              state.status == ImatchStatus.loadingWave;

          final locationField = config.fieldByKey('communeId') ??
              const JourneyFieldConfig(
                  key: 'communeId', type: 'SELECT', required: true);
          final dateField = config.fieldByKey('checkIn') ??
              const JourneyFieldConfig(
                  key: 'checkIn', type: 'DATE', required: true);
          final guestsField = config.fieldByKey('guests') ??
              const JourneyFieldConfig(
                  key: 'guests', type: 'INTEGER', min: 1, max: 20);
          final budgetField = config.fieldByKey('budgetMin') ??
              const JourneyFieldConfig(
                  key: 'budgetMin', type: 'AMOUNT', currency: 'XOF');

          final sentenceStyle = AppTypography.font(
            fontSize: 27,
            fontWeight: FontWeight.w400,
            color: const Color(0xFF6B6F7A),
            height: 1.5,
          );

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Spacer(flex: 2),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 12,
                    children: [
                      Text('Je cherche à', style: sentenceStyle),
                      ImatchSentenceChip(
                        text: criteria.hasLocation
                            ? criteria.displayCity
                            : 'Cocody',
                        isPlaceholder: !criteria.hasLocation,
                        onTap: () => _onTapField(locationField, criteria),
                      ),
                      Text('du', style: sentenceStyle),
                      ImatchSentenceChip(
                        text: ImatchDynamicFieldHelper.formatDateRangeSentence(
                          criteria.checkIn,
                          criteria.checkOut,
                        ),
                        isPlaceholder: !criteria.hasDates,
                        onTap: () => _onTapField(dateField, criteria),
                      ),
                      Text('pour', style: sentenceStyle),
                      ImatchSentenceChip(
                        text: ImatchDynamicFieldHelper.formatGuestsSentence(
                          criteria.guests,
                        ),
                        onTap: () => _onTapField(guestsField, criteria),
                      ),
                      Text(', entre', style: sentenceStyle),
                      ImatchSentenceChip(
                        text: ImatchDynamicFieldHelper.formatBudgetSentence(
                          criteria.budgetMin,
                          criteria.budgetMax,
                        ),
                        isPlaceholder:
                            criteria.budgetMin == null && criteria.budgetMax == null,
                        onTap: () => _onTapField(budgetField, criteria),
                      ),
                    ],
                  ),
                  const Spacer(flex: 3),
                  SizedBox(
                    height: 54,
                    child: ElevatedButton(
                      onPressed: isLoading ? null : () => _onSubmit(state),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.immoBrandPrimary,
                        disabledBackgroundColor:
                            AppColors.immoBrandPrimary.withValues(alpha: 0.6),
                        foregroundColor: AppColors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
                      child: isLoading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: AppColors.white,
                              ),
                            )
                          : Text(
                              'Voir ce qui est libre',
                              style: AppTypography.font(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: AppColors.white,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    "Rien n'est débité. Vous payez seulement le logement que vous acceptez.",
                    textAlign: TextAlign.center,
                    style: AppTypography.font(
                      fontSize: 12,
                      height: 1.4,
                      color: const Color(0xFF9EA4B0),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
