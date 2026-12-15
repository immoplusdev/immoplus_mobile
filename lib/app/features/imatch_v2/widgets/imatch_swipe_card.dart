import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:immoplus/app/design_system/design_system.dart';
import 'package:immoplus/app/features/imatch_v2/data/imatch_v2_models.dart';
import 'package:immoplus/app/features/imatch_v2/widgets/fields/imatch_dynamic_field_helper.dart';

/// Contrôleur permettant de déclencher un swipe gauche ou droite depuis
/// les boutons d'action (`✕` et `♡`) sous la carte.
class ImatchDeckController {
  VoidCallback? _swipeLeft;
  VoidCallback? _swipeRight;

  void _attach({
    required VoidCallback onLeft,
    required VoidCallback onRight,
  }) {
    _swipeLeft = onLeft;
    _swipeRight = onRight;
  }

  void _detach() {
    _swipeLeft = null;
    _swipeRight = null;
  }

  void swipeLeft() => _swipeLeft?.call();
  void swipeRight() => _swipeRight?.call();
}

/// Deck de cartes style Tinder avec carte suivante en arrière-plan,
/// rotation fluide au drag et déclenchement programmatique.
class ImatchSwipeDeck extends StatefulWidget {
  final ImatchCardModel currentCard;
  final ImatchCardModel? nextCard;
  final ImatchCardModel? thirdCard;
  final ImatchDeckController controller;
  final ValueChanged<ImatchCardModel> onSwipeLeft;
  final ValueChanged<ImatchCardModel> onSwipeRight;
  final ValueChanged<ImatchCardModel> onToggleSave;

  const ImatchSwipeDeck({
    super.key,
    required this.currentCard,
    this.nextCard,
    this.thirdCard,
    required this.controller,
    required this.onSwipeLeft,
    required this.onSwipeRight,
    required this.onToggleSave,
  });

  @override
  State<ImatchSwipeDeck> createState() => _ImatchSwipeDeckState();
}

class _ImatchSwipeDeckState extends State<ImatchSwipeDeck>
    with SingleTickerProviderStateMixin {
  Offset _dragOffset = Offset.zero;
  late AnimationController _animController;
  Animation<Offset>? _offsetAnim;
  bool _isAnimatingOut = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    )..addListener(() {
        if (_offsetAnim != null && mounted) {
          setState(() => _dragOffset = _offsetAnim!.value);
        }
      });

    widget.controller._attach(
      onLeft: () => _animateOut(isRight: false),
      onRight: () => _animateOut(isRight: true),
    );
  }

  @override
  void didUpdateWidget(covariant ImatchSwipeDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentCard.listingId != widget.currentCard.listingId) {
      _dragOffset = Offset.zero;
      _isAnimatingOut = false;
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller._detach();
      widget.controller._attach(
        onLeft: () => _animateOut(isRight: false),
        onRight: () => _animateOut(isRight: true),
      );
    }
  }

  @override
  void dispose() {
    widget.controller._detach();
    _animController.dispose();
    super.dispose();
  }

  void _animateBack() {
    _offsetAnim = Tween<Offset>(
      begin: _dragOffset,
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutBack,
    ));
    _animController.forward(from: 0);
  }

  void _animateOut({required bool isRight}) {
    if (_isAnimatingOut) return;
    _isAnimatingOut = true;
    final screenW = MediaQuery.of(context).size.width;
    final target = Offset(isRight ? screenW * 1.35 : -screenW * 1.35, -24);

    _offsetAnim = Tween<Offset>(
      begin: _dragOffset,
      end: target,
    ).animate(CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    ));

    final card = widget.currentCard;
    _animController.forward(from: 0).then((_) {
      if (!mounted) return;
      setState(() {
        _dragOffset = Offset.zero;
        _isAnimatingOut = false;
      });
      if (isRight) {
        widget.onSwipeRight(card);
      } else {
        widget.onSwipeLeft(card);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.of(context).size.width;
    final threshold = screenW * 0.26;
    final dragProgress = (_dragOffset.dx / threshold).clamp(-1.0, 1.0);
    final absProgress = dragProgress.abs();
    final angle = _dragOffset.dx * 0.00085;
    final stampOpacity = ((absProgress - 0.08) / 0.65).clamp(0.0, 1.0);
    final stampScale = 0.84 + (0.16 * stampOpacity);

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // 3ème carte (fond de pile, légèrement visible derrière)
        if (widget.thirdCard != null)
          Positioned.fill(
            child: Transform.translate(
              offset: Offset(-4 * (1 - absProgress), -7 * (1 - absProgress)),
              child: Transform.rotate(
                angle: -0.055 * (1 - absProgress * 0.4),
                child: Transform.scale(
                  scale: 0.94 + (0.03 * absProgress),
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: 0.55 + (0.20 * absProgress),
                      child: ImatchResidenceCard(
                        key: ValueKey('bg2_${widget.thirdCard!.listingId}'),
                        card: widget.thirdCard!,
                        autoPlay: false,
                        onToggleSave: () {},
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

        // 2ème carte (visible inclinée derrière la carte active comme la maquette)
        if (widget.nextCard != null)
          Positioned.fill(
            child: Transform.translate(
              offset: Offset(6 * (1 - absProgress), -5 * (1 - absProgress)),
              child: Transform.rotate(
                angle: -0.042 * (1 - absProgress),
                child: Transform.scale(
                  scale: 0.975 + (0.025 * absProgress),
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: 0.85 + (0.15 * absProgress),
                      child: ImatchResidenceCard(
                        key: ValueKey('bg_${widget.nextCard!.listingId}'),
                        card: widget.nextCard!,
                        autoPlay: false,
                        onToggleSave: () {},
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

        // Carte active draggable
        Positioned.fill(
          child: GestureDetector(
            onPanUpdate: (details) {
              if (_isAnimatingOut) return;
              setState(() {
                _dragOffset +=
                    Offset(details.delta.dx, details.delta.dy * 0.25);
              });
            },
            onPanEnd: (details) {
              if (_isAnimatingOut) return;
              final velocityX = details.velocity.pixelsPerSecond.dx;
              if (_dragOffset.dx > threshold || velocityX > 700) {
                _animateOut(isRight: true);
              } else if (_dragOffset.dx < -threshold || velocityX < -700) {
                _animateOut(isRight: false);
              } else {
                _animateBack();
              }
            },
            child: Transform.translate(
              offset: _dragOffset,
              child: Transform.rotate(
                angle: angle,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ImatchResidenceCard(
                      key: ValueKey('fg_${widget.currentCard.listingId}'),
                      card: widget.currentCard,
                      onToggleSave: () =>
                          widget.onToggleSave(widget.currentCard),
                    ),

                    // Badge "OUI" (vert) au swipe droite — animé en fade + scale
                    if (dragProgress > 0.08)
                      Positioned(
                        top: 96,
                        left: 22,
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: stampOpacity,
                            child: Transform.scale(
                              scale: stampScale,
                              child: _SwipeDecisionStamp(
                                label: 'OUI',
                                borderColor: const Color(0xFF1F8F3D),
                                textColor: const Color(0xFF1F8F3D),
                              ),
                            ),
                          ),
                        ),
                      ),

                    // Badge "NON" (rouge) au swipe gauche — animé en fade + scale
                    if (dragProgress < -0.08)
                      Positioned(
                        top: 96,
                        right: 22,
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: stampOpacity,
                            child: Transform.scale(
                              scale: stampScale,
                              child: _SwipeDecisionStamp(
                                label: 'NON',
                                borderColor: const Color(0xFFFF1A24),
                                textColor: const Color(0xFFD50000),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SwipeDecisionStamp extends StatelessWidget {
  final String label;
  final Color borderColor;
  final Color textColor;

  const _SwipeDecisionStamp({
    required this.label,
    required this.borderColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: borderColor, width: 2.5),
        boxShadow: [
          BoxShadow(
            color: borderColor.withValues(alpha: 0.22),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Text(
        label,
        style: AppTypography.font(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: textColor,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

/// Carte visuelle d'une résidence dans le deck Imatch V2,
/// fidèle à la maquette Figma.
class ImatchResidenceCard extends StatefulWidget {
  final ImatchCardModel card;
  // Nullable to keep hot reload safe for widget instances created before this
  // field existed; null retains the default active-card behavior.
  final bool? autoPlay;
  final VoidCallback onToggleSave;

  const ImatchResidenceCard({
    super.key,
    required this.card,
    this.autoPlay,
    required this.onToggleSave,
  });

  @override
  State<ImatchResidenceCard> createState() => _ImatchResidenceCardState();
}

class _ImatchResidenceCardState extends State<ImatchResidenceCard> {
  int _photoIndex = 0;
  Timer? _photoTimer;
  bool _hasStartedPreloading = false;
  bool _storyImagesReady = false;
  int _preloadGeneration = 0;

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hasStartedPreloading) {
      _hasStartedPreloading = true;
      _preloadStoryImages();
    }
  }

  @override
  void didUpdateWidget(covariant ImatchResidenceCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.card.listingId != widget.card.listingId) {
      _photoIndex = 0;
    }
    if (oldWidget.autoPlay != widget.autoPlay ||
        oldWidget.card.listingId != widget.card.listingId ||
        oldWidget.card.imageUrls.length != widget.card.imageUrls.length) {
      _photoTimer?.cancel();
      _storyImagesReady = false;
      _preloadGeneration++;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _preloadStoryImages();
      });
    }
  }

  Future<void> _preloadStoryImages() async {
    _photoTimer?.cancel();
    final images = widget.card.imageUrls;
    if (widget.autoPlay == false || images.length < 2) return;

    final generation = ++_preloadGeneration;
    final listingId = widget.card.listingId;
    try {
      await Future.wait(
        images.map(
          (url) => precacheImage(CachedNetworkImageProvider(url), context),
        ),
      );
    } catch (_) {
      // Keep the first photo visible if an image cannot be prepared.
      return;
    }

    if (!mounted ||
        generation != _preloadGeneration ||
        listingId != widget.card.listingId) {
      return;
    }
    _storyImagesReady = true;
    _startPhotoTimer();
  }

  void _startPhotoTimer() {
    if (!_storyImagesReady || widget.autoPlay == false) return;
    _photoTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted) return;
      setState(() {
        _photoIndex = (_photoIndex + 1) % widget.card.imageUrls.length;
      });
    });
  }

  @override
  void dispose() {
    _preloadGeneration++;
    _photoTimer?.cancel();
    super.dispose();
  }

  void _onTapPhotoArea(TapUpDetails details, double cardWidth) {
    final total = widget.card.imageUrls.length;
    if (total <= 1) return;
    final dx = details.localPosition.dx;
    setState(() {
      _photoIndex = dx < cardWidth * 0.35
          ? (_photoIndex - 1 + total) % total
          : (_photoIndex + 1) % total;
    });
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final images = card.imageUrls;
    final safeIndex =
        images.isEmpty ? 0 : _photoIndex.clamp(0, images.length - 1);
    final currentImage = images.isNotEmpty ? images[safeIndex] : null;
    final tags = card.highlightTags;

    return LayoutBuilder(
      builder: (context, constraints) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Container(
            color: const Color(0xFF1D2230),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Photo plein cadre + navigation au tap gauche/droite
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => _onTapPhotoArea(d, constraints.maxWidth),
                  child: currentImage != null
                      ? CachedNetworkImage(
                          imageUrl: currentImage,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => Container(
                            color: const Color(0xFF262B38),
                            child: const Center(
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white54,
                              ),
                            ),
                          ),
                          errorWidget: (_, __, ___) => _fallbackImage(),
                        )
                      : _fallbackImage(),
                ),

                // Dégradé haut + bas pour lisibilité
                IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.0, 0.25, 0.55, 1.0],
                        colors: [
                          Colors.black.withValues(alpha: 0.42),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.20),
                          Colors.black.withValues(alpha: 0.84),
                        ],
                      ),
                    ),
                  ),
                ),

                // Barres de progression photo en haut
                if (images.length > 1)
                  Positioned(
                    top: 14,
                    left: 16,
                    right: 16,
                    child: Row(
                      children: List.generate(images.length, (i) {
                        final active = i == safeIndex;
                        return Expanded(
                          child: Container(
                            height: 3.5,
                            margin: EdgeInsets.only(
                                right: i == images.length - 1 ? 0 : 6),
                            decoration: BoxDecoration(
                              color: active
                                  ? AppColors.white
                                  : AppColors.white.withValues(alpha: 0.38),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),

                // Badge "Libre pour vos dates" + bouton Enregistrer
                Positioned(
                  top: images.length > 1 ? 28 : 18,
                  left: 16,
                  right: 16,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              card.availability.label,
                              style: AppTypography.font(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.black,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              card.availability.confirmedAgoLabel,
                              style: AppTypography.font(
                                fontSize: 9,
                                color: const Color(0xFF7B8190),
                              ),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: widget.onToggleSave,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.white.withValues(alpha: 0.85),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            card.isSaved ? Iconsax.heart5 : Iconsax.heart,
                            size: 20,
                            color: card.isSaved
                                ? const Color(0xFFE91E79)
                                : AppColors.black,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Infos résidence + chips + prix en bas
                Positioned(
                  left: 18,
                  right: 18,
                  bottom: 18,
                  child: IgnorePointer(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          card.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.font(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppColors.white,
                            height: 1.12,
                          ),
                        ),
                        if (card.location.displayLine.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            card.location.displayLine,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.font(
                              fontSize: 11,
                              color: AppColors.white.withValues(alpha: 0.88),
                            ),
                          ),
                        ],
                        if (tags.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: tags
                                .map(
                                  (tag) => Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 9, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: AppColors.white
                                          .withValues(alpha: 0.72),
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: Text(
                                      tag,
                                      style: AppTypography.font(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w500,
                                        color: const Color(0xFF1A1D24),
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Container(
                          height: 1,
                          color: AppColors.white.withValues(alpha: 0.35),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${ImatchDynamicFieldHelper.formatAmountDot(card.pricing.nightly)} F',
                                  style: AppTypography.font(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.white,
                                  ),
                                ),
                                Text(
                                  'Par nuitée',
                                  style: AppTypography.font(
                                    fontSize: 12,
                                    color:
                                        AppColors.white.withValues(alpha: 0.82),
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${ImatchDynamicFieldHelper.formatAmountDot(card.pricing.total)} F',
                                  style: AppTypography.font(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.white,
                                  ),
                                ),
                                Text(
                                  'Total · ${card.pricing.nights} nuit${card.pricing.nights > 1 ? 's' : ''}',
                                  style: AppTypography.font(
                                    fontSize: 12,
                                    color:
                                        AppColors.white.withValues(alpha: 0.82),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _fallbackImage() {
    return Container(
      color: const Color(0xFF2B3140),
      child: const Center(
        child: Icon(Iconsax.house, size: 54, color: Colors.white38),
      ),
    );
  }
}
