import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:immoplus/app/core/enums/analytics/residence_entry_point.dart';
import 'package:immoplus/app/data/models/remote/home_feed/for_you_bien_item.dart';
import 'package:immoplus/app/data/models/remote/home_feed/for_you_residence_item.dart';
import 'package:immoplus/app/data/models/remote/home_feed/property_badge_dto.dart';
import 'package:immoplus/app/design_system/design_system.dart';
import 'package:immoplus/app/features/estate_detail/estate_page.dart';
import 'package:immoplus/app/features/residence_detail/residence_page.dart';
import 'package:immoplus/app/widgets/tickets_cards/components/residence_rotating_badge.dart';
import 'package:immoplus/app/utils/currency_formatter.dart';
import 'package:immoplus/app/utils/utils.dart';
import 'package:shimmer/shimmer.dart';

/// Carte verticale pour l'affichage en liste (ex: "Trouver un logement", "Acheter un bien", "Trouver un Séjour")
/// Affiche la grande image avec coins arrondis, titre, chips, badge VIP/Nouveau,
/// prix en gras et description.
class ForYouVerticalCard extends StatelessWidget {
  final String id;
  final String title;
  final String? imageUrl;
  final String? location;
  final int? price;
  final String? currency;
  final int? weekendNightlyPrice;
  final bool weekendNightlyEnabled;
  final int? advanceNoticeDays;
  final int? weeklyDiscountMinNights;
  final num? weeklyDiscountPercent;
  final double? averageRating;
  final int? totalReviews;
  final bool isRent;
  final bool isResidence;
  final String? description;
  final List<String> chips;
  final PropertyBadgeDto? badge;
  final VoidCallback? onTap;

  const ForYouVerticalCard({
    super.key,
    required this.id,
    required this.title,
    this.imageUrl,
    this.location,
    this.price,
    this.currency,
    this.weekendNightlyPrice,
    this.weekendNightlyEnabled = false,
    this.advanceNoticeDays,
    this.weeklyDiscountMinNights,
    this.weeklyDiscountPercent,
    this.averageRating,
    this.totalReviews,
    this.isRent = false,
    this.isResidence = false,
    this.description,
    this.chips = const [],
    this.badge,
    this.onTap,
  });

  bool get _hasAdvanceNotice =>
      isResidence && advanceNoticeDays != null && advanceNoticeDays! > 0;

  bool get _hasWeekendPrice =>
      isResidence && weekendNightlyPrice != null && weekendNightlyPrice! > 0;

  bool get _hasRating =>
      isResidence && averageRating != null && averageRating! > 0;

  bool get _hasWeeklyDiscount =>
      isResidence &&
      weeklyDiscountPercent != null &&
      weeklyDiscountPercent! > 0;

  String get _weeklyDiscountLabel {
    final pct = weeklyDiscountPercent!;
    final pctStr = pct == pct.roundToDouble()
        ? pct.toInt().toString()
        : pct.toStringAsFixed(1);
    final minNights =
        (weeklyDiscountMinNights != null && weeklyDiscountMinNights! > 0)
            ? weeklyDiscountMinNights!
            : 7;
    return 'Réduction de $pctStr % à partir de $minNights nuits.';
  }

  String get _advanceNoticeLabel {
    final days = advanceNoticeDays ?? 0;
    return days == 1
        ? 'Réserver au moins 1 jour en avance.'
        : 'Réserver au moins $days jours en avance.';
  }

  factory ForYouVerticalCard.fromBien({
    Key? key,
    required ForYouBienItem bien,
    VoidCallback? onTap,
  }) {
    final computedChips = <String>[];
    if (bien.chips.isNotEmpty) {
      computedChips.addAll(bien.chips);
    } else {
      if (bien.location != null && bien.location!.isNotEmpty) {
        computedChips.add(bien.location!);
      }
      if (bien.typeBienImmobilier != null &&
          bien.typeBienImmobilier!.isNotEmpty) {
        computedChips.add(bien.typeBienImmobilier!);
      }
    }

    return ForYouVerticalCard(
      key: key,
      id: bien.bienId,
      title: bien.name,
      imageUrl: bien.imageUrl,
      location: bien.location,
      price: bien.price,
      currency: bien.currency ?? 'FCFA',
      isRent: bien.aLouer,
      description: bien.description,
      chips: computedChips,
      badge: bien.badge,
      onTap: onTap,
    );
  }

  factory ForYouVerticalCard.fromResidence({
    Key? key,
    required ForYouResidenceItem residence,
    VoidCallback? onTap,
  }) {
    final computedChips = <String>[];
    if (residence.chips.isNotEmpty) {
      computedChips.addAll(residence.chips);
    } else {
      if (residence.location != null && residence.location!.isNotEmpty) {
        computedChips.add(residence.location!);
      }
    }

    return ForYouVerticalCard(
      key: key,
      id: residence.residenceId,
      title: residence.name,
      imageUrl: residence.imageUrl,
      location: residence.location,
      price: residence.pricePerNight,
      currency: residence.currency ?? 'FCFA',
      weekendNightlyPrice: residence.weekendNightlyPrice,
      weekendNightlyEnabled: residence.weekendNightlyEnabled,
      advanceNoticeDays: residence.advanceNoticeDays,
      weeklyDiscountMinNights: residence.weeklyDiscountMinNights,
      weeklyDiscountPercent: residence.weeklyDiscountPercent,
      averageRating: residence.averageRating,
      totalReviews: residence.totalReviews,
      isRent: true,
      isResidence: true,
      description: residence.description,
      chips: computedChips,
      badge: residence.badge,
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.immoBorderDefault, width: 1.0),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap ??
              () {
                context.push(
                  isResidence
                      ? ResidencePage.route(
                          id,
                          entryPoint: ResidenceEntryPoint.homeFeed,
                        )
                      : EstatePage.route(id),
                );
              },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildImage(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildTitle(),
                    if (_hasRating) ...[
                      const Gap(6),
                      _buildRating(),
                    ],
                    const Gap(8),
                    _buildChipsAndBadge(),
                    if (price != null || _hasWeekendPrice) ...[
                      const Gap(8),
                      _buildPrice(),
                    ],
                    if (description != null &&
                        description!.trim().isNotEmpty) ...[
                      const Gap(6),
                      _buildDescription(),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImage() {
    final sourceUrl = imageUrl?.trim() ?? '';
    // Le nouvel endpoint peut fournir soit un identifiant de fichier, soit une
    // URL CDN complète. Ne jamais préfixer une URL déjà résolue.
    final formattedUrl =
        sourceUrl.startsWith('http://') || sourceUrl.startsWith('https://')
            ? sourceUrl
            : sourceUrl.isNotEmpty
                ? Utils.getImagePath(id: sourceUrl)
                : '';

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(23)),
      child: SizedBox(
        width: double.infinity,
        height: 220,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CachedNetworkImage(
              imageUrl: formattedUrl,
              fit: BoxFit.cover,
              memCacheWidth: 800,
              fadeInDuration: Duration.zero,
              fadeOutDuration: Duration.zero,
              placeholder: (context, url) => Shimmer.fromColors(
                baseColor: AppColors.immoBorderStrong,
                highlightColor: AppColors.immoBgSurfaceMuted,
                period: const Duration(milliseconds: 500),
                child: Container(color: AppColors.white),
              ),
              errorWidget: (context, url, error) => Container(
                color: AppColors.immoBorderDefault,
                child: Center(
                  child: FaIcon(
                    FontAwesomeIcons.images,
                    size: 50,
                    color: AppColors.immoTextDisabled,
                  ),
                ),
              ),
            ),
            if (_hasAdvanceNotice || _hasWeeklyDiscount)
              Positioned(
                top: 12,
                left: 12,
                right: 12,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: ResidenceRotatingBadge(
                    noticeBadge: _hasAdvanceNotice
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Iconsax.calendar_1,
                                  size: 13,
                                  color: AppColors.black,
                                ),
                                const Gap(5),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      _advanceNoticeLabel,
                                      maxLines: 1,
                                      style: AppTypography.font(
                                        fontSize: 10.5,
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
                    discountBadge:
                        _hasWeeklyDiscount ? _buildWeeklyDiscountBadge() : null,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTitle() {
    return Text(
      title,
      style: AppTypography.font(
        fontWeight: FontWeight.bold,
        fontSize: 18,
        color: AppColors.black,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _buildRating() {
    return Row(
      children: [
        Icon(
          Iconsax.star1,
          size: 15,
          color: AppColors.primary,
        ),
        const Gap(4),
        Text(
          averageRating!.toStringAsFixed(1),
          style: AppTypography.font(
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: AppColors.black,
          ),
        ),
        if (totalReviews != null && totalReviews! > 0) ...[
          const Gap(4),
          Text(
            '($totalReviews avis)',
            style: AppTypography.font(
              color: AppColors.immoTextSecondary,
              fontSize: 13,
            ),
          ),
        ],
        if (location != null && location!.trim().isNotEmpty) ...[
          const Gap(6),
          Text(
            '·',
            style: AppTypography.font(
              color: AppColors.immoTextSecondary,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
          const Gap(6),
          Expanded(
            child: Text(
              location!,
              style: AppTypography.font(
                color: AppColors.immoTextSecondary,
                fontSize: 13,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildWeeklyDiscountBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.local_offer_outlined,
              size: 13, color: AppColors.black),
          const Gap(5),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                _weeklyDiscountLabel,
                maxLines: 1,
                style: AppTypography.font(
                  fontSize: 10.5,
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

  Widget _buildChipsAndBadge() {
    final hasChips = chips.isNotEmpty;
    final hasBadge = badge != null && badge!.label.isNotEmpty;

    if (!hasChips && !hasBadge) return const SizedBox.shrink();

    final visibleChips = chips.take(hasBadge ? 2 : 3).toList(growable: false);
    final tags = <Widget>[
      ...visibleChips.map((chipText) => _buildTag(label: chipText)),
      if (hasBadge)
        _buildTag(
          label: badge!.label,
          backgroundColor: AppColors.transparent,
          borderColor: const Color(0xFFFFC400),
          textColor: const Color(0xFFFFC400),
          fontWeight: FontWeight.w700,
        ),
    ];

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: tags,
    );
  }

  Widget _buildTag({
    required String label,
    Color? backgroundColor,
    Color? borderColor,
    Color? textColor,
    FontWeight fontWeight = FontWeight.w500,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 2, 8, 2),
      decoration: BoxDecoration(
        color: backgroundColor ?? AppColors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: borderColor ?? AppColors.black,
          width: 1.0,
        ),
      ),
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.font(
          fontSize: 8,
          fontWeight: fontWeight,
          color: textColor ?? AppColors.black87,
        ),
      ),
    );
  }

  Widget _buildPrice() {
    final displayCurrency = currency ?? 'FCFA';

    if (_hasWeekendPrice) {
      final formattedWeekend =
          CurrencyFormatter().format(weekendNightlyPrice.toString());
      if (weekendNightlyEnabled) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: 'Week-end · $formattedWeekend $displayCurrency',
                    style: AppTypography.font(
                      fontWeight: FontWeight.w900,
                      fontSize: 17,
                      color: AppColors.black,
                    ),
                  ),
                  TextSpan(
                    text: ' / nuit',
                    style: AppTypography.font(
                      color: AppColors.immoTextSecondary,
                      fontWeight: FontWeight.w400,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            if (price != null) ...[
              const Gap(3),
              Text(
                '${CurrencyFormatter().format(price.toString())} $displayCurrency / nuit',
                style: AppTypography.font(
                  color: AppColors.immoTextSecondary,
                  fontWeight: FontWeight.w400,
                  fontSize: 13,
                  decoration: TextDecoration.lineThrough,
                ),
              ),
            ],
          ],
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (price != null)
            RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text:
                        '${CurrencyFormatter().format(price.toString())} $displayCurrency',
                    style: AppTypography.font(
                      fontWeight: FontWeight.w900,
                      fontSize: 17,
                      color: AppColors.black,
                    ),
                  ),
                  TextSpan(
                    text: ' / nuit',
                    style: AppTypography.font(
                      color: AppColors.immoTextSecondary,
                      fontWeight: FontWeight.w400,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          const Gap(3),
          Text(
            'Week-end · $formattedWeekend $displayCurrency / nuit',
            style: AppTypography.font(
              color: AppColors.immoTextSecondary,
              fontWeight: FontWeight.w400,
              fontSize: 13,
              decoration: TextDecoration.lineThrough,
            ),
          ),
        ],
      );
    }

    final formattedPrice = CurrencyFormatter().format(price.toString());

    return RichText(
      text: TextSpan(
        children: [
          TextSpan(
            text: '$formattedPrice $displayCurrency',
            style: AppTypography.font(
              fontWeight: FontWeight.w900,
              fontSize: 17,
              color: AppColors.black,
            ),
          ),
          if (isResidence)
            TextSpan(
              text: ' / nuit',
              style: AppTypography.font(
                color: AppColors.immoTextSecondary,
                fontWeight: FontWeight.w400,
                fontSize: 13,
              ),
            )
          else if (isRent)
            TextSpan(
              text: ' /mois',
              style: AppTypography.font(
                color: AppColors.immoTextSecondary,
                fontWeight: FontWeight.w400,
                fontSize: 13,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDescription() {
    return Text(
      description!,
      style: AppTypography.font(
        color: AppColors.immoTextSecondary,
        fontSize: 13,
        height: 1.3,
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}
