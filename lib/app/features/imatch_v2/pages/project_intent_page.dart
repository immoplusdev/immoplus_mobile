import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:immoplus/app/constants/constantes.dart';
import 'package:immoplus/app/data/enums/home_feed_scope.dart';
import 'package:immoplus/app/design_system/design_system.dart';
import 'package:immoplus/app/features/for_you/screens/scope_feed_page.dart';
import 'package:immoplus/app/features/home_page/home_page.dart';
import 'package:immoplus/app/features/imatch_v2/pages/imatch_criteria_page.dart';
import 'package:immoplus/app/logic/bloc/navigation_cubit.dart';

/// Page d'intention projet affichée au démarrage (avant l'accueil) et accessible
/// depuis le sélecteur "Séjour ∨" d'Imatch.
class ProjectIntentPage extends StatefulWidget {
  const ProjectIntentPage({super.key, this.canPop = false});

  static const String routePath = '/project-intent';
  static const String name = 'project_intent';

  /// `true` lorsqu'elle est ouverte depuis le sélecteur d'Imatch (permet retour).
  final bool canPop;

  @override
  State<ProjectIntentPage> createState() => _ProjectIntentPageState();
}

class _ProjectIntentPageState extends State<ProjectIntentPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  late final Animation<double> _headerFade;
  late final Animation<Offset> _headerSlide;

  late final Animation<double> _card1Fade;
  late final Animation<double> _card1Scale;
  late final Animation<double> _card1SlideY;

  late final Animation<double> _card2Fade;
  late final Animation<double> _card2Scale;
  late final Animation<double> _card2SlideY;

  late final Animation<double> _card3Fade;
  late final Animation<double> _card3Scale;
  late final Animation<double> _card3SlideY;

  late final Animation<double> _footerFade;
  late final Animation<Offset> _footerSlide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 980),
    );

    _headerFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.38, curve: Curves.easeOut),
    );
    _headerSlide = Tween<Offset>(
      begin: const Offset(0, 0.14),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.42, curve: Curves.easeOutCubic),
    ));

    // Carte 1 : fade + bouncing fluide épuré
    _card1Fade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.14, 0.54, curve: Curves.easeOut),
    );
    _card1Scale = Tween<double>(begin: 0.84, end: 1.0).animate(CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.14, 0.68, curve: Curves.easeOutBack),
    ));
    _card1SlideY = Tween<double>(begin: 28, end: 0).animate(CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.14, 0.68, curve: Curves.easeOutBack),
    ));

    // Carte 2 : échelonnée
    _card2Fade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.26, 0.66, curve: Curves.easeOut),
    );
    _card2Scale = Tween<double>(begin: 0.84, end: 1.0).animate(CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.26, 0.80, curve: Curves.easeOutBack),
    ));
    _card2SlideY = Tween<double>(begin: 28, end: 0).animate(CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.26, 0.80, curve: Curves.easeOutBack),
    ));

    // Carte 3 : échelonnée
    _card3Fade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.38, 0.78, curve: Curves.easeOut),
    );
    _card3Scale = Tween<double>(begin: 0.84, end: 1.0).animate(CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.38, 0.92, curve: Curves.easeOutBack),
    ));
    _card3SlideY = Tween<double>(begin: 28, end: 0).animate(CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.38, 0.92, curve: Curves.easeOutBack),
    ));

    // Lien bas
    _footerFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.62, 1.0, curve: Curves.easeOut),
    );
    _footerSlide = Tween<Offset>(
      begin: const Offset(0, 0.25),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.62, 1.0, curve: Curves.easeOutCubic),
    ));

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _openResidenceFlow(BuildContext context) {
    context.pushNamed(ImatchCriteriaPage.name);
  }

  void _openRentFlow(BuildContext context) {
    context.push(
      ScopeFeedPage.routePath,
      extra: {
        'scope': HomeFeedScope.rent,
        'title': HomeFeedScope.rent.defaultTitle,
      },
    );
  }

  void _openBuyFlow(BuildContext context) {
    context.push(
      ScopeFeedPage.routePath,
      extra: {
        'scope': HomeFeedScope.buy,
        'title': HomeFeedScope.buy.defaultTitle,
      },
    );
  }

  void _discoverApp(BuildContext context) {
    context.read<NavigationCubit>().switchPage(PageState.home);
    context.goNamed(HomePage.name);
  }

  Widget _buildAnimatedCard({
    required Animation<double> fade,
    required Animation<double> scale,
    required Animation<double> slideY,
    required double angle,
    required Widget child,
  }) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Opacity(
          opacity: fade.value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, slideY.value),
            child: Transform.scale(
              scale: scale.value,
              child: Transform.rotate(
                angle: angle,
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final cardWidth =
                math.min((constraints.maxWidth - 92) / 2, 146.0);
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 24,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // En-tête animé
                    Column(
                      children: [
                        if (widget.canPop)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: IconButton(
                              onPressed: () => context.pop(),
                              icon: const Icon(Icons.arrow_back_ios_new,
                                  size: 20, color: AppColors.black),
                            ),
                          )
                        else
                          const SizedBox(height: 36),
                        FadeTransition(
                          opacity: _headerFade,
                          child: SlideTransition(
                            position: _headerSlide,
                            child: Column(
                              children: [
                                Text(
                                  'Vous êtes là pour quoi ?',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.font(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF14171F),
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 22),
                                  child: Text(
                                    "On adapte tout à votre besoin. Les logements, les prix, les questions qu'on vous pose.",
                                    textAlign: TextAlign.center,
                                    style: AppTypography.font(
                                      fontSize: 13,
                                      height: 1.45,
                                      color: const Color(0xFF9AA0AE),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),

                    // Les 3 cartes inclinées façon Figma avec fade-bouncing fluide
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildAnimatedCard(
                                fade: _card1Fade,
                                scale: _card1Scale,
                                slideY: _card1SlideY,
                                angle: -0.10,
                                child: _IntentCard(
                                  width: cardWidth,
                                  imagePath: 'assets/img/residence1.png',
                                  line1: 'Trouver une',
                                  line2: 'Résidence',
                                  borderColor: const Color(0xFFEA1678),
                                  badgeBgColor: const Color(0xFFFFEAF3),
                                  badgeIconColor: const Color(0xFFEA1678),
                                  icon: Iconsax.calendar,
                                  onTap: () => _openResidenceFlow(context),
                                ),
                              ),
                              const SizedBox(width: 28),
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: _buildAnimatedCard(
                                  fade: _card2Fade,
                                  scale: _card2Scale,
                                  slideY: _card2SlideY,
                                  angle: 0.12,
                                  child: _IntentCard(
                                    width: cardWidth,
                                    imagePath: 'assets/img/logement2.png',
                                    line1: 'Trouver un',
                                    line2: 'Logement',
                                    borderColor: const Color(0xFFF87B83),
                                    badgeBgColor: const Color(0xFFFFEDEE),
                                    badgeIconColor: const Color(0xFFE85C6B),
                                    icon: Iconsax.home_2,
                                    onTap: () => _openRentFlow(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          _buildAnimatedCard(
                            fade: _card3Fade,
                            scale: _card3Scale,
                            slideY: _card3SlideY,
                            angle: 0.0,
                            child: _IntentCard(
                              width: cardWidth,
                              imagePath: 'assets/img/bien3.png',
                              line1: 'Acheter un',
                              line2: 'Bien',
                              borderColor: const Color(0xFFF6A144),
                              badgeBgColor: const Color(0xFFFFF3E4),
                              badgeIconColor: const Color(0xFFF39C38),
                              icon: Iconsax.buildings_2,
                              onTap: () => _openBuyFlow(context),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Lien bas "Découvrir l'application →"
                    Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: FadeTransition(
                        opacity: _footerFade,
                        child: SlideTransition(
                          position: _footerSlide,
                          child: TextButton(
                            onPressed: () => _discoverApp(context),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  "Découvrir l'application",
                                  style: AppTypography.font(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.immoBrandPrimary,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 18,
                                  color: AppColors.immoBrandPrimary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _IntentCard extends StatefulWidget {
  final double width;
  final String imagePath;
  final String line1;
  final String line2;
  final Color borderColor;
  final Color badgeBgColor;
  final Color badgeIconColor;
  final IconData icon;
  final VoidCallback onTap;

  const _IntentCard({
    required this.width,
    required this.imagePath,
    required this.line1,
    required this.line2,
    required this.borderColor,
    required this.badgeBgColor,
    required this.badgeIconColor,
    required this.icon,
    required this.onTap,
  });

  @override
  State<_IntentCard> createState() => _IntentCardState();
}

class _IntentCardState extends State<_IntentCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final imageHeight = widget.width * 0.68;
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: Container(
          width: widget.width,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 15),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: widget.borderColor, width: 2.6),
            boxShadow: [
              BoxShadow(
                color: widget.borderColor.withValues(alpha: 0.08),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: imageHeight + 4,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.asset(
                        widget.imagePath,
                        width: double.infinity,
                        height: imageHeight,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      right: -5,
                      bottom: -2,
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: widget.badgeBgColor,
                          shape: BoxShape.circle,
                          border:
                              Border.all(color: AppColors.white, width: 2.2),
                        ),
                        child: Icon(
                          widget.icon,
                          size: 14,
                          color: widget.badgeIconColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.line1,
                textAlign: TextAlign.center,
                style: AppTypography.font(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: const Color(0xFF949AA8),
                ),
              ),
              const SizedBox(height: 1),
              Text(
                widget.line2,
                textAlign: TextAlign.center,
                style: AppTypography.font(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF14171F),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
