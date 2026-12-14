import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:immoplus/app/design_system/design_system.dart';
import 'package:immoplus/app/features/referral/logic/referral_cubit.dart';
import 'package:immoplus/app/features/wallet/pages/wallet_page.dart';
import 'package:share_plus/share_plus.dart';

/// Écran « Parrainage » client (code personnel, partage et accès aux récompenses).
class ReferralPage extends StatelessWidget {
  const ReferralPage({super.key});

  static const String name = 'referral_page';
  static String routePath() => '/referral';

  @override
  Widget build(BuildContext context) {
    return BlocProvider<ReferralCubit>(
      create: (_) => ReferralCubit()..load(),
      child: const _ReferralView(),
    );
  }
}

class _ReferralView extends StatelessWidget {
  const _ReferralView();

  static const Color _kBrandBlue = Color(0xFF213EEB);
  static const Color _kCardBorder = Color(0xFFE6E8EF);
  static const Color _kCodeBg = Color(0xFFF1F4FF);
  static const Color _kCodeBorder = Color(0xFF93A8F5);
  static const Color _kSoftBlue = Color(0xFFEEF2FF);
  static const Color _kTitleColor = Color(0xFF121826);
  static const Color _kMutedColor = Color(0xFF6B7280);

  String _formatAmount(int amount) {
    return amount.toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (_) => ' ',
        );
  }

  Future<void> _copyCode(String code) async {
    if (code.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: code));
    EasyLoading.showToast(
      'Code copié dans le presse-papiers',
      toastPosition: EasyLoadingToastPosition.bottom,
    );
  }

  Future<void> _shareCode(BuildContext context, String shareText) async {
    if (shareText.isEmpty) return;

    Rect shareOrigin;
    final box = context.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize && box.size.width > 0 && box.size.height > 0) {
      shareOrigin = box.localToGlobal(Offset.zero) & box.size;
    } else {
      final size = MediaQuery.sizeOf(context);
      shareOrigin = Rect.fromLTWH(
        0,
        0,
        size.width > 0 ? size.width : 1,
        size.height > 0 ? size.height / 2 : 1,
      );
    }

    await SharePlus.instance.share(
      ShareParams(
        text: shareText,
        subject: 'Parrainage ImmoPlus',
        sharePositionOrigin: shareOrigin,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        surfaceTintColor: AppColors.white,
        elevation: 0,
        centerTitle: true,
        leadingWidth: 68,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Center(
            child: InkWell(
              onTap: () => context.pop(),
              borderRadius: BorderRadius.circular(24),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.white,
                  border: Border.all(color: _kCardBorder),
                ),
                child: const Icon(
                  Icons.chevron_left_rounded,
                  color: _kTitleColor,
                  size: 24,
                ),
              ),
            ),
          ),
        ),
        title: Text(
          'Parrainage',
          style: AppTypography.font(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: _kTitleColor,
          ),
        ),
      ),
      body: SafeArea(
        child: BlocBuilder<ReferralCubit, ReferralState>(
          builder: (context, state) {
            return RefreshIndicator(
              color: _kBrandBlue,
              onRefresh: () => context.read<ReferralCubit>().load(),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeroBanner(),
                    const SizedBox(height: 18),
                    _buildCodeCard(context, state),
                    const SizedBox(height: 24),
                    _buildHowItWorksSection(),
                    const SizedBox(height: 22),
                    _buildRewardsCard(context, state),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeroBanner() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _kBrandBlue,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Iconsax.gift,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Invitez, gagnez 1 000 F',
                  style: AppTypography.font(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Votre filleul obtient 15 % de réduction sur une réservation. Vous recevez 1 000 F dans votre coffre après la confirmation de son paiement.',
            style: AppTypography.font(
              fontSize: 13.5,
              height: 1.45,
              color: Colors.white.withValues(alpha: 0.9),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCodeCard(BuildContext context, ReferralState state) {
    final code = state.codeModel?.code ?? '';
    final shareText = state.codeModel?.shareText ?? '';
    final isLoading = state.isLoading && code.isEmpty;
    final hasError = state.status == ReferralStatus.error && code.isEmpty;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _kCardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Votre code personnel',
            style: AppTypography.font(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: _kMutedColor,
            ),
          ),
          const SizedBox(height: 14),
          DottedBorder(
            color: _kCodeBorder,
            strokeWidth: 1.5,
            dashPattern: const [6, 5],
            borderType: BorderType.RRect,
            radius: const Radius.circular(16),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              decoration: BoxDecoration(
                color: _kCodeBg,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Center(
                child: isLoading
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: _kBrandBlue,
                        ),
                      )
                    : hasError
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                state.errorMessage ??
                                    'Impossible de charger votre code.',
                                textAlign: TextAlign.center,
                                style: AppTypography.font(
                                  fontSize: 13,
                                  color: AppColors.immoFeedbackError,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () =>
                                    context.read<ReferralCubit>().load(),
                                child: Text(
                                  'Réessayer',
                                  style: AppTypography.font(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: _kBrandBlue,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              code.isNotEmpty ? code : '—',
                              style: AppTypography.font(
                                fontSize: 25,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.6,
                                color: _kTitleColor,
                              ),
                            ),
                          ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: OutlinedButton.icon(
                    onPressed: code.isEmpty ? null : () => _copyCode(code),
                    icon: const Icon(Iconsax.copy, size: 18),
                    label: Text(
                      'Copier',
                      style: AppTypography.font(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _kBrandBlue,
                      side: const BorderSide(color: _kBrandBlue, width: 1.3),
                      shape: const StadiumBorder(),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Builder(
                  builder: (buttonContext) => SizedBox(
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: shareText.isEmpty
                          ? null
                          : () => _shareCode(buttonContext, shareText),
                      icon: const Icon(Iconsax.send_2, size: 18),
                      label: Text(
                        'Partager',
                        style: AppTypography.font(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _kBrandBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHowItWorksSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Comment ça marche',
          style: AppTypography.font(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: _kTitleColor,
          ),
        ),
        const SizedBox(height: 16),
        _buildStepItem(
          number: '1',
          title: 'Partagez votre code',
          subtitle: 'Envoyez-le à vos proches par message ou sur les réseaux.',
        ),
        const SizedBox(height: 16),
        _buildStepItem(
          number: '2',
          title: 'Votre filleul réserve',
          subtitle: 'Il bénéficie de 15 % de réduction sur sa réservation.',
        ),
        const SizedBox(height: 16),
        _buildStepItem(
          number: '3',
          title: 'Vous êtes crédité',
          subtitle:
              '1 000 F arrivent dans votre coffre une fois son paiement confirmé.',
        ),
      ],
    );
  }

  Widget _buildStepItem({
    required String number,
    required String title,
    required String subtitle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: const BoxDecoration(
            color: _kSoftBlue,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            number,
            style: AppTypography.font(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: _kBrandBlue,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTypography.font(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: _kTitleColor,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: AppTypography.font(
                  fontSize: 13,
                  height: 1.4,
                  color: _kMutedColor,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRewardsCard(BuildContext context, ReferralState state) {
    final balanceText = '${_formatAmount(state.rewards.balance)} F';

    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: () => context.pushNamed(WalletPage.name),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _kCardBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: _kSoftBlue,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Iconsax.wallet_3,
                  color: _kBrandBlue,
                  size: 21,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mes récompenses',
                      style: AppTypography.font(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _kTitleColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Solde parrainage : $balanceText',
                      style: AppTypography.font(
                        fontSize: 13,
                        color: _kMutedColor,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: _kTitleColor,
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
