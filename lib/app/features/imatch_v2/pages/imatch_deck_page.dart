import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:immoplus/app/constants/constantes.dart';
import 'package:immoplus/app/design_system/design_system.dart';
import 'package:immoplus/app/features/imatch_v2/data/imatch_v2_models.dart';
import 'package:immoplus/app/features/imatch_v2/logic/imatch_cubit.dart';
import 'package:immoplus/app/features/imatch_v2/logic/imatch_state.dart';
import 'package:immoplus/app/features/imatch_v2/pages/imatch_criteria_page.dart';
import 'package:immoplus/app/features/imatch_v2/pages/project_intent_page.dart';
import 'package:immoplus/app/features/imatch_v2/widgets/fields/imatch_dynamic_field_helper.dart';
import 'package:immoplus/app/features/imatch_v2/widgets/imatch_confirmation_sheet.dart';
import 'package:immoplus/app/features/imatch_v2/widgets/imatch_proposal_dialog.dart';
import 'package:immoplus/app/features/imatch_v2/widgets/imatch_swipe_card.dart';
import 'package:immoplus/app/features/residence_detail/residence_page.dart';
import 'package:immoplus/app/logic/bloc/navigation_cubit.dart';

/// Nouvel écran principal **Imatch V2** (onglet index 0).
///
/// Affiche :
/// - En-tête `Imatch` + sélecteur `Séjour ∨` (ouvre `ProjectIntentPage`)
/// - Barre de critères éditables (`Cocody`, `14 oct. - 17 oct.`, `Budget`, `3 pers`)
/// - Deck swipeable style rencontre + boutons `✕`, `♡`, `ⓘ`
/// - Dialog de deck suivant (`CONTINUE`) et propositions de dates J+1..J+7
/// - Sheet de confirmation `"C'est libre pour vous."` + paiement V2
class ImatchDeckPage extends StatefulWidget {
  const ImatchDeckPage({super.key});

  static const String routePath = '/for_me';
  static const String name = 'imatch_v2';

  @override
  State<ImatchDeckPage> createState() => _ImatchDeckPageState();
}

class _ImatchDeckPageState extends State<ImatchDeckPage> {
  final ImatchDeckController _deckController = ImatchDeckController();
  bool _isDialogOpen = false;

  @override
  void initState() {
    super.initState();
    context.read<NavigationCubit>().switchPage(PageState.forMe);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final cubit = context.read<ImatchCubit>();
      if (cubit.state.status == ImatchStatus.initial) {
        await cubit.restoreStoredSessionIfAny();
      }
    });
  }

  Future<void> _editChip(
      JourneyFieldConfig field, ImatchCriteria current) async {
    final updated = await ImatchDynamicFieldHelper.openFieldSheet(
      context: context,
      field: field,
      current: current,
    );
    if (updated != null && mounted) {
      await context.read<ImatchCubit>().updateCriteriaFromDeck(updated);
    }
  }

  Future<void> _onLikeCard(ImatchCardModel card) async {
    final cubit = context.read<ImatchCubit>();
    await cubit.likeCard(card, source: 'SWIPE');
    if (!mounted) return;

    final sessionId = cubit.state.sessionId ?? '';
    final continueExploring = await ImatchConfirmationSheet.show(
      context,
      card: card,
      sessionId: sessionId,
      initialHold: cubit.state.holdFor(card.listingId),
    );

    if (!mounted) return;
    if (continueExploring == true) {
      cubit.advanceAfterLikeSheet();
    }
  }

  Future<void> _handleWaveExhausted(ImatchState state) async {
    if (_isDialogOpen || !mounted) return;
    _isDialogOpen = true;
    try {
      final cubit = context.read<ImatchCubit>();

      // Le deck suivant est maintenant proposé dans une carte swipable.
      if (state.hasMoreConfirmedStock || state.remainingConfirmedCount > 0) {
        return;
      }

      // 2. Sinon, parcourir les propositions J+1 à J+7 (swipe gauche/droite ou boutons)
      while (mounted && cubit.state.hasMoreProposals) {
        final proposal = cubit.state.currentProposal;
        if (proposal == null || !mounted) break;
        final accepted = await ImatchProposalDialog.show(
          context,
          proposal: proposal,
        );
        if (!mounted || accepted == null) break;
        final loaded = await cubit.respondToProposal(
          proposal: proposal,
          accept: accepted,
        );
        if (loaded || !mounted) break;
      }
    } finally {
      _isDialogOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        bottom: false,
        child: BlocConsumer<ImatchCubit, ImatchState>(
          listenWhen: (prev, curr) =>
              prev.status != curr.status &&
              curr.status == ImatchStatus.waveExhausted,
          listener: (context, state) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _handleWaveExhausted(state);
            });
          },
          builder: (context, state) {
            return Column(
              children: [
                _buildHeader(context),
                if (state.hasSession) _buildCriteriaBar(context, state),
                Expanded(
                  child: _buildBody(context, state),
                ),
                // Espace pour la bottom navigation bar flottante
                SizedBox(height: bottomPadding + 84),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: SizedBox(
        height: 40,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Text(
              'Imatch',
              style: AppTypography.font(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.black,
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onTap: () => context.pushNamed(
                  ProjectIntentPage.name,
                  extra: true,
                ),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFE4E7EE)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Séjour',
                        style: AppTypography.font(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.black,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: AppColors.black,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCriteriaBar(BuildContext context, ImatchState state) {
    final config = state.config ?? JourneyConfigModel.fallbackStay();
    final criteria = state.criteria;

    final locationField = config.fieldByKey('communeId') ??
        const JourneyFieldConfig(key: 'communeId', type: 'SELECT');
    final dateField = config.fieldByKey('checkIn') ??
        const JourneyFieldConfig(key: 'checkIn', type: 'DATE');
    final budgetField = config.fieldByKey('budgetMin') ??
        const JourneyFieldConfig(key: 'budgetMin', type: 'AMOUNT');
    final guestsField = config.fieldByKey('guests') ??
        const JourneyFieldConfig(
            key: 'guests', type: 'INTEGER', min: 1, max: 20);

    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        children: [
          _CriteriaChipPill(
            icon: Iconsax.location,
            label: criteria.displayCity,
            onTap: () => _editChip(locationField, criteria),
          ),
          const SizedBox(width: 8),
          _CriteriaChipPill(
            icon: Iconsax.calendar,
            label: ImatchDynamicFieldHelper.formatDateRangeChip(
              criteria.checkIn,
              criteria.checkOut,
            ),
            onTap: () => _editChip(dateField, criteria),
          ),
          const SizedBox(width: 8),
          _CriteriaChipPill(
            icon: Iconsax.wallet_2,
            label: ImatchDynamicFieldHelper.formatBudgetChip(
              criteria.budgetMin,
              criteria.budgetMax,
            ),
            onTap: () => _editChip(budgetField, criteria),
          ),
          const SizedBox(width: 8),
          _CriteriaChipPill(
            icon: Iconsax.people,
            label: ImatchDynamicFieldHelper.formatGuestsChip(criteria.guests),
            onTap: () => _editChip(guestsField, criteria),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, ImatchState state) {
    if (state.status == ImatchStatus.loadingWave ||
        state.status == ImatchStatus.loadingConfig) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.immoBrandPrimary),
            const SizedBox(height: 14),
            Text(
              'Recherche des logements libres...',
              style: AppTypography.font(
                fontSize: 14,
                color: const Color(0xFF7B8190),
              ),
            ),
          ],
        ),
      );
    }

    if (!state.hasSession || state.status == ImatchStatus.collectingCriteria) {
      return _EmptyPromptView(
        icon: Iconsax.search_favorite,
        title: 'Trouvez votre résidence idéale',
        subtitle:
            'Indiquez votre commune, vos dates et votre budget pour découvrir des logements confirmés et immédiatement disponibles.',
        buttonLabel: 'Définir mes critères',
        onTap: () => context.pushNamed(ImatchCriteriaPage.name),
      );
    }

    if (state.status == ImatchStatus.error) {
      return _EmptyPromptView(
        icon: Iconsax.warning_2,
        title: 'Oups, une erreur est survenue',
        subtitle: state.errorMessage ??
            'Impossible de charger les résidences pour le moment.',
        buttonLabel: 'Réessayer',
        onTap: () =>
            context.read<ImatchCubit>().submitCriteriaAndLoadInitialWave(),
      );
    }

    final currentCard = state.currentCard;
    if (currentCard == null) {
      if (state.hasMoreConfirmedStock || state.remainingConfirmedCount > 0) {
        return Column(
          children: [
            const SizedBox(height: 28),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 0.94,
                    child: _NextDeckPromptCard(
                      remainingCount: state.remainingConfirmedCount,
                      onContinue: () => context
                          .read<ImatchCubit>()
                          .loadNextWave(source: 'CONTINUE'),
                      onEditCriteria: () =>
                          context.pushNamed(ImatchCriteriaPage.name),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Glissez à droite pour continuer, à gauche pour modifier',
              textAlign: TextAlign.center,
              style: AppTypography.font(
                fontSize: 12,
                color: const Color(0xFF9AA0AE),
              ),
            ),
            const SizedBox(height: 6),
          ],
        );
      }

      return _EmptyPromptView(
        icon: Iconsax.house,
        title: state.hasMoreConfirmedStock
            ? 'Encore des résidences disponibles'
            : (state.hasMoreProposals
                ? 'Autres dates disponibles'
                : 'Plus de résidences pour ces critères'),
        subtitle: state.hasMoreConfirmedStock
            ? 'Chargez le deck suivant pour découvrir la suite de votre sélection.'
            : (state.hasMoreProposals
                ? 'Nous avons trouvé des logements libres sur des dates proches.'
                : 'Essayez d\'ajuster vos dates, votre budget ou votre commune.'),
        buttonLabel: state.hasMoreConfirmedStock
            ? 'Voir le deck suivant'
            : (state.hasMoreProposals
                ? 'Voir les propositions'
                : 'Modifier mes critères'),
        onTap: () {
          if (state.hasMoreConfirmedStock) {
            context.read<ImatchCubit>().loadNextWave(source: 'CONTINUE');
          } else if (state.hasMoreProposals) {
            _handleWaveExhausted(state);
          } else {
            context.pushNamed(ImatchCriteriaPage.name);
          }
        },
      );
    }

    return Column(
      children: [
        const SizedBox(height: 28),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: ImatchSwipeDeck(
              currentCard: currentCard,
              nextCard: state.nextCard,
              thirdCard: state.thirdCard,
              controller: _deckController,
              onSwipeLeft: (card) =>
                  context.read<ImatchCubit>().passCard(card, source: 'SWIPE'),
              onSwipeRight: (card) => _onLikeCard(card),
              onToggleSave: (card) =>
                  context.read<ImatchCubit>().toggleSaveCard(card),
            ),
          ),
        ),
        const SizedBox(height: 26),
        // Boutons d'action : ✕, ♡ (rose), ⓘ
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _ActionCircleButton(
              size: 56,
              backgroundColor: AppColors.white,
              borderColor: const Color(0xFFEAECEF),
              icon: Icons.close_rounded,
              iconColor: const Color(0xFFE53935),
              iconSize: 28,
              onTap: _deckController.swipeLeft,
            ),
            const SizedBox(width: 22),
            _ActionCircleButton(
              size: 68,
              backgroundColor: const Color(0xFFE91E79),
              icon: Iconsax.heart,
              iconColor: AppColors.white,
              iconSize: 30,
              shadowColor: const Color(0xFFE91E79).withValues(alpha: 0.32),
              onTap: _deckController.swipeRight,
            ),
            const SizedBox(width: 22),
            _ActionCircleButton(
              size: 56,
              backgroundColor: AppColors.white,
              borderColor: const Color(0xFFEAECEF),
              icon: Icons.info_outline_rounded,
              iconColor: const Color(0xFF1F2430),
              iconSize: 26,
              onTap: () {
                if (currentCard.listingId.isNotEmpty) {
                  context.pushNamed(
                    ResidencePage.name,
                    pathParameters: {'idProduct': currentCard.listingId},
                  );
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Glissez à droite pour aimer, à gauche pour passer',
          style: AppTypography.font(
            fontSize: 12,
            color: const Color(0xFF9AA0AE),
          ),
        ),
        const SizedBox(height: 6),
      ],
    );
  }
}

class _NextDeckPromptCard extends StatefulWidget {
  final int remainingCount;
  final VoidCallback onContinue;
  final VoidCallback onEditCriteria;

  const _NextDeckPromptCard({
    required this.remainingCount,
    required this.onContinue,
    required this.onEditCriteria,
  });

  @override
  State<_NextDeckPromptCard> createState() => _NextDeckPromptCardState();
}

class _NextDeckPromptCardState extends State<_NextDeckPromptCard> {
  Offset _dragOffset = Offset.zero;

  void _finishSwipe(DragEndDetails details, double width) {
    final dx = _dragOffset.dx;
    final velocity = details.velocity.pixelsPerSecond.dx;
    final continueDeck = dx > width * 0.22 || velocity > 700;
    final editCriteria = dx < -width * 0.22 || velocity < -700;
    setState(() => _dragOffset = Offset.zero);
    if (continueDeck) {
      widget.onContinue();
    } else if (editCriteria) {
      widget.onEditCriteria();
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final progress =
            (_dragOffset.dx / (constraints.maxWidth * 0.22)).clamp(-1.0, 1.0);
        return GestureDetector(
          onPanUpdate: (details) => setState(() {
            _dragOffset += Offset(details.delta.dx, details.delta.dy * 0.2);
          }),
          onPanEnd: (details) => _finishSwipe(details, constraints.maxWidth),
          child: Transform.translate(
            offset: _dragOffset,
            child: Transform.rotate(
              angle: _dragOffset.dx * 0.00055,
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  color: AppColors.white,
                  border: Border.all(color: const Color(0xFFE7E9F8)),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF35232D).withValues(alpha: 0.10),
                      blurRadius: 22,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Stack(
                    children: [
                      Column(
                        children: [
                          SizedBox(
                            height: 112,
                            width: double.infinity,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Positioned.fill(
                                  child: CustomPaint(
                                    painter: _NextDeckWavePainter(),
                                  ),
                                ),
                                Positioned(
                                  top: 32,
                                  child: Container(
                                    width: 48,
                                    height: 48,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFFFE4F0),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Iconsax.layer,
                                      size: 24,
                                      color: Color(0xFFE91E79),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(24, 2, 24, 20),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Deck suivant prêt',
                                    textAlign: TextAlign.center,
                                    style: AppTypography.font(
                                      fontSize: 23,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.black,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Vous avez parcouru ce lot. Il reste encore des logements disponibles pour vos dates.',
                                    textAlign: TextAlign.center,
                                    style: AppTypography.font(
                                      fontSize: 13.5,
                                      height: 1.4,
                                      color: const Color(0xFF8C92A0),
                                    ),
                                  ),
                                  if (widget.remainingCount > 0) ...[
                                    const SizedBox(height: 18),
                                    Text(
                                      '${widget.remainingCount} résidence${widget.remainingCount > 1 ? 's' : ''} restante${widget.remainingCount > 1 ? 's' : ''}',
                                      style: AppTypography.font(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.immoBrandPrimary,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 22),
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 12,
                                    children: [
                                      TextButton(
                                        onPressed: widget.onEditCriteria,
                                        child: Text(
                                          'Modifier',
                                          style: AppTypography.font(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                            color: const Color(0xFF7B8190),
                                          ),
                                        ),
                                      ),
                                      ElevatedButton(
                                        onPressed: widget.onContinue,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              AppColors.immoBrandPrimary,
                                          foregroundColor: AppColors.white,
                                          elevation: 0,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 20,
                                            vertical: 13,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(24),
                                          ),
                                        ),
                                        child: Text(
                                          'Voir le deck suivant',
                                          style: AppTypography.font(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (progress > 0.08)
                        Positioned(
                          top: 24,
                          right: 22,
                          child: _DeckDecisionStamp(
                            label: 'OUI',
                            color: const Color(0xFF1F8F3D),
                          ),
                        ),
                      if (progress < -0.08)
                        Positioned(
                          top: 24,
                          left: 22,
                          child: _DeckDecisionStamp(
                            label: 'NON',
                            color: const Color(0xFFE53935),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _NextDeckWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFFFEBF3)
      ..style = PaintingStyle.fill;
    final path = Path()
      ..lineTo(0, size.height * 0.88)
      ..quadraticBezierTo(
        size.width * 0.25,
        size.height * 0.72,
        size.width * 0.52,
        size.height * 0.44,
      )
      ..quadraticBezierTo(
        size.width * 0.76,
        size.height * 0.22,
        size.width,
        size.height * 0.85,
      )
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DeckDecisionStamp extends StatelessWidget {
  final String label;
  final Color color;

  const _DeckDecisionStamp({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color, width: 2),
      ),
      child: Text(
        label,
        style: AppTypography.font(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: color,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _CriteriaChipPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _CriteriaChipPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE4E7EE)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: const Color(0xFF1F2430)),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTypography.font(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF1F2430),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionCircleButton extends StatelessWidget {
  final double size;
  final Color backgroundColor;
  final Color? borderColor;
  final Color? shadowColor;
  final IconData icon;
  final Color iconColor;
  final double iconSize;
  final VoidCallback onTap;

  const _ActionCircleButton({
    required this.size,
    required this.backgroundColor,
    this.borderColor,
    this.shadowColor,
    required this.icon,
    required this.iconColor,
    required this.iconSize,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: backgroundColor,
          shape: BoxShape.circle,
          border: borderColor != null ? Border.all(color: borderColor!) : null,
          boxShadow: [
            BoxShadow(
              color: shadowColor ?? Colors.black.withValues(alpha: 0.06),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Icon(icon, color: iconColor, size: iconSize),
      ),
    );
  }
}

class _EmptyPromptView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String buttonLabel;
  final VoidCallback onTap;

  const _EmptyPromptView({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: Color(0xFFEEF1FF),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 30, color: AppColors.immoBrandPrimary),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTypography.font(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: AppTypography.font(
                fontSize: 14,
                height: 1.45,
                color: const Color(0xFF7B8190),
              ),
            ),
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: onTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.immoBrandPrimary,
                foregroundColor: AppColors.white,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                ),
              ),
              child: Text(
                buttonLabel,
                style: AppTypography.font(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
