import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:gap/gap.dart';
import 'package:iconsax/iconsax.dart';
import 'package:immoplus/app/core/config/injection.dart';
import 'package:immoplus/app/core/network/utils/session_manager.dart';
import 'package:immoplus/app/design_system/design_system.dart';
import 'package:immoplus/app/features/referral/pages/referral_page.dart';
import 'package:immoplus/app/widgets/custom_button.dart';

/// Propose le parrainage une fois par session, après l'arrivée sur l'accueil.
class ReferralInvitationPrompt {
  ReferralInvitationPrompt._();

  static bool _shownThisSession = false;
  static bool _isShowing = false;

  static Future<void> showIfEligible({
    required BuildContext context,
    Duration delay = Duration.zero,
  }) async {
    if (_shownThisSession || _isShowing) return;
    if (getIt<SessionManager>().currentUser == null) return;

    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (!context.mounted || _shownThisSession || _isShowing) return;
    if (getIt<SessionManager>().currentUser == null) return;

    _isShowing = true;
    _shownThisSession = true;
    try {
      final openReferral = await showModalBottomSheet<bool>(
        context: context,
        useRootNavigator: true,
        backgroundColor: Colors.transparent,
        barrierColor: Colors.black.withValues(alpha: 0.6),
        isScrollControlled: true,
        builder: (sheetContext) => ReferralInvitationSheet(
          onOpenReferral: () =>
              Navigator.of(sheetContext, rootNavigator: true).pop(true),
          onDismiss: () =>
              Navigator.of(sheetContext, rootNavigator: true).pop(false),
        ),
      );

      if (openReferral == true && context.mounted) {
        context.pushNamed(ReferralPage.name);
      }
    } finally {
      _isShowing = false;
    }
  }
}

class ReferralInvitationSheet extends StatelessWidget {
  const ReferralInvitationSheet({
    super.key,
    required this.onOpenReferral,
    required this.onDismiss,
  });

  final VoidCallback onOpenReferral;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final bottomGap = bottomPadding > 0 ? bottomPadding + 16 : 28.0;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomGap),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 24,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(28, 32, 28, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.immoBrandPrimarySubtle,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Iconsax.gift,
                size: 32,
                color: AppColors.immoBrandPrimary,
              ),
            ),
            const Gap(20),
            Text(
              'Partagez, invitez et gagnez des bonus',
              textAlign: TextAlign.center,
              style: AppTypography.font(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.immoTextPrimary,
                height: 1.35,
              ),
            ),
            const Gap(10),
            Text(
              'Partagez votre code de parrainage pour gagner jusqu’à 50 000 F de bonus. Vos amis bénéficient d’une réduction sur leur première réservation.',
              textAlign: TextAlign.center,
              style: AppTypography.font(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: AppColors.immoTextSecondary,
                height: 1.5,
              ),
            ),
            const Gap(24),
            CustomButtom(
              text: 'Découvrir mon code',
              color: AppColors.immoBrandPrimary,
              borderRadius: BorderRadius.circular(25),
              fontSize: 16,
              onClick: onOpenReferral,
            ),
            const Gap(8),
            TextButton(
              onPressed: onDismiss,
              child: Text(
                'Plus tard',
                style: AppTypography.font(
                  fontSize: 15,
                  color: AppColors.immoTextSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
