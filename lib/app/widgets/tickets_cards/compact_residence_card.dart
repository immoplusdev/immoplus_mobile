import 'package:immoplus/app/core/enums/analytics/residence_entry_point.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:immoplus/app/design_system/design_system.dart';
import 'package:immoplus/app/constants/constantes.dart';
import 'package:immoplus/app/core/config/injection.dart';
import 'package:immoplus/app/core/network/utils/constants.dart';
import 'package:immoplus/app/data/models/remote/residence/residence_model.dart';
import 'package:immoplus/app/extensions/string_extension.dart';
import 'package:immoplus/app/features/for_me/logic/favories_utils.dart';
import 'package:immoplus/app/features/residence_detail/residence_page.dart';
import 'package:immoplus/app/utils/currency_formatter.dart';
import 'package:immoplus/app/utils/utils.dart';
import 'package:immoplus/app/widgets/tickets_cards/components/rating_component.dart';
import 'package:immoplus/app/widgets/tickets_cards/components/residence_rotating_badge.dart';
import 'package:shimmer/shimmer.dart';

class CompactResidenceCard extends StatefulWidget {
  const CompactResidenceCard({
    super.key,
    required this.residence,
    this.showRating = true,
    this.showName = true,
    this.showLocation = true,
    this.entryPoint,
  });

  final ResidenceModel residence;
  final bool showRating;
  final bool showName;
  final bool showLocation;
  final ResidenceEntryPoint? entryPoint;

  @override
  State<CompactResidenceCard> createState() => _CompactResidenceCardState();
}

class _CompactResidenceCardState extends State<CompactResidenceCard> {
  final favoriesUtils = getIt<FavoriesUtils>();
  final ValueNotifier<bool> _liked = ValueNotifier(false);

  double? get _ratingValue =>
      widget.residence.averageRating ?? widget.residence.score?.toDouble();

  bool get _hasRating => _ratingValue != null && _ratingValue! > 0;

  bool get _hasAdvanceNotice =>
      widget.residence.advanceNoticeDays != null &&
      widget.residence.advanceNoticeDays! > 0;

  bool get _hasWeeklyDiscount =>
      widget.residence.weeklyDiscountPercent != null &&
      widget.residence.weeklyDiscountPercent! > 0;

  String get _weeklyDiscountLabel {
    final pct = widget.residence.weeklyDiscountPercent!;
    final pctStr = pct == pct.roundToDouble()
        ? pct.toInt().toString()
        : pct.toStringAsFixed(1);
    final minNights = (widget.residence.weeklyDiscountMinNights != null &&
            widget.residence.weeklyDiscountMinNights! > 0)
        ? widget.residence.weeklyDiscountMinNights!
        : 7;
    return 'Réduction de $pctStr % à partir de $minNights nuits.';
  }

  @override
  void initState() {
    super.initState();
    favoriesUtils.isFavorite(widget.residence.id).then((value) {
      _liked.value = value;
    });
  }

  @override
  void dispose() {
    _liked.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: neirResidenceCardWidth,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          Constantes.tempPage = Utils.getCurrentLocation();
          context.push(
            ResidencePage.route(
              widget.residence.id,
              entryPoint: widget.entryPoint,
            ),
            extra: widget.residence,
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(
                width: double.infinity,
                height: 170,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Image de fond
                    _buildBackgroundImage(),

                    if (_hasAdvanceNotice || _hasWeeklyDiscount)
                      Positioned(
                        top: 10,
                        left: 10,
                        right: 10,
                        child: Align(
                          alignment: Alignment.topLeft,
                          child: ResidenceRotatingBadge(
                            noticeBadge: _hasAdvanceNotice
                                ? Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.white,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Iconsax.calendar_1,
                                          size: 11,
                                          color: AppColors.black,
                                        ),
                                        const Gap(4),
                                        Flexible(
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerLeft,
                                            child: Text(
                                              widget.residence
                                                          .advanceNoticeDays ==
                                                      1
                                                  ? 'Réserver au moins 1 jour en avance.'
                                                  : 'Réserver au moins ${widget.residence.advanceNoticeDays} jours en avance.',
                                              maxLines: 1,
                                              style: AppTypography.font(
                                                fontSize: 8.5,
                                                fontWeight: FontWeight.w500,
                                                color: AppColors.black,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : null,
                            discountBadge: _hasWeeklyDiscount
                                ? _buildWeeklyDiscountBadge()
                                : null,
                          ),
                        ),
                      )
                    // Rating en haut à gauche (optionnel)
                    else if (widget.showRating) ...[
                      _buildGradientOverlay(),
                      Positioned(
                        top: 12,
                        left: 12,
                        child: RatingComponent(
                          rating: (widget.residence.score ?? 0).toDouble(),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const Gap(8),
            _buildResidenceInfo(context),
          ],
        ),
      ),
    );
  }

  /// Image de fond avec placeholder
  Widget _buildBackgroundImage() {
    final imageUrl = widget.residence.images.isNotEmpty
        ? Utils.getImagePath(id: widget.residence.images.first)
        : '';

    return CachedNetworkImage(
      imageUrl: imageUrl,
      fit: BoxFit.cover,
      memCacheWidth: 600,
      fadeInDuration: Duration.zero,
      fadeOutDuration: Duration.zero,
      placeholder: (context, url) => Shimmer.fromColors(
        baseColor: AppColors.gray300,
        highlightColor: AppColors.gray100,
        period: const Duration(milliseconds: 500),
        child: Container(
          color: AppColors.white,
        ),
      ),
      errorWidget: (context, url, error) => Container(
        color: AppColors.gray200,
        child: Center(
          child: Icon(
            FontAwesomeIcons.images.data,
            size: 60,
            color: AppColors.gray400,
          ),
        ),
      ),
    );
  }

  /// Gradient overlay du bas vers le haut
  Widget _buildGradientOverlay() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.transparent,
            AppColors.black.withOpacity(0.3),
            AppColors.black.withOpacity(0.7),
          ],
          stops: const [0.3, 0.6, 1.0],
        ),
      ),
    );
  }

  /// Informations de la résidence : titre, localisation puis prix, empilés
  /// sous l'image (fond blanc, pas d'overlay).
  Widget _buildResidenceInfo(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Nom de la résidence
        if (widget.showName)
          Text(
            widget.residence.nom.capitalizeFirst(),
            style: AppTypography.button.copyWith(
              fontWeight: FontWeight.bold,
              color: AppColors.gray950,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),

        // Note moyenne + Avis + Localisation
        if ((widget.showRating && _hasRating) || widget.showLocation) ...[
          const Gap(3),
          _buildRatingAndLocation(),
        ],

        const Gap(8),

        // Prix
        if (widget.residence.weekendNightlyPrice != null &&
            widget.residence.weekendNightlyPrice! > 0) ...[
          if (widget.residence.weekendNightlyEnabled) ...[
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text:
                          'Week-end · ${CurrencyFormatter().format(widget.residence.weekendNightlyPrice.toString())} XOF',
                      style: AppTypography.button.copyWith(
                        fontWeight: FontWeight.w900,
                        color: AppColors.black,
                      ),
                    ),
                    TextSpan(
                      text: ' / nuit',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.gray500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Gap(2),
            Text(
              '${CurrencyFormatter().format(widget.residence.prixReservation.toString())} XOF / nuit',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.gray500,
                decoration: TextDecoration.lineThrough,
              ),
            ),
          ] else ...[
            RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text:
                        '${CurrencyFormatter().format(widget.residence.prixReservation.toString())} XOF',
                    style: AppTypography.button.copyWith(
                      fontWeight: FontWeight.w900,
                      color: AppColors.black,
                    ),
                  ),
                  TextSpan(
                    text: ' / nuit',
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.gray500,
                    ),
                  ),
                ],
              ),
            ),
            const Gap(2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                'Week-end · ${CurrencyFormatter().format(widget.residence.weekendNightlyPrice.toString())} XOF / nuit',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.gray500,
                  decoration: TextDecoration.lineThrough,
                ),
              ),
            ),
          ],
        ] else ...[
          if (widget.residence.hasReduction)
            Text(
              '${CurrencyFormatter().format(widget.residence.prixReservation.toString())} Fcfa',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.gray1000,
                decoration: TextDecoration.lineThrough,
              ),
            ),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text:
                      '${CurrencyFormatter().format((widget.residence.hasReduction ? widget.residence.prixReduit : widget.residence.prixReservation).toString())} Fcfa',
                  style: AppTypography.button.copyWith(
                    fontWeight: FontWeight.w900,
                    color: widget.residence.hasReduction
                        ? AppColors.red600
                        : AppColors.black,
                  ),
                ),
                TextSpan(
                  text: '/nuit',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.gray500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildRatingAndLocation() {
    final locationText =
        "${widget.residence.adresse}${widget.residence.communeModel?.name != null ? ', ${widget.residence.communeModel!.name}' : ''}"
            .trim();
    final hasLocation = widget.showLocation && locationText.isNotEmpty;
    final showRatingText = widget.showRating && _hasRating;
    final reviewsCount = widget.residence.totalReviews;

    return Row(
      children: [
        if (showRatingText) ...[
          Icon(
            Iconsax.star1,
            size: 13,
            color: AppColors.primary,
          ),
          const Gap(3),
          Text(
            _ratingValue!.toStringAsFixed(1),
            style: AppTypography.bodySmall.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.gray950,
            ),
          ),
          if (reviewsCount != null && reviewsCount > 0) ...[
            const Gap(2),
            Text(
              '($reviewsCount avis)',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.gray500,
              ),
            ),
          ],
          if (hasLocation) ...[
            const Gap(4),
            Text(
              '·',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.gray500,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Gap(4),
          ],
        ],
        if (hasLocation)
          Expanded(
            child: Text(
              locationText,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.gray500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
    );
  }

  Widget _buildWeeklyDiscountBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.local_offer_outlined,
              size: 11, color: AppColors.black),
          const Gap(4),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                _weeklyDiscountLabel,
                maxLines: 1,
                style: AppTypography.font(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.black,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Bouton favori (commenté)
  // Widget _buildFavoriteButton() {
  //   return ValueListenableBuilder<bool>(
  //     valueListenable: _liked,
  //     builder: (context, isLiked, _) {
  //       return ResidenceFavoriteButton(
  //         isFavorite: isLiked,
  //         onTap: () async {
  //           if (_liked.value) {
  //             await favoriesUtils.deleteFavoriteByItemId(widget.residence.id);
  //           } else {
  //             await favoriesUtils.addResidenceToFavorites(widget.residence);
  //           }
  //           _liked.value = !isLiked;
  //         },
  //       );
  //     },
  //   );
  // }
}
