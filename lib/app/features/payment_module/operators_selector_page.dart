import 'package:immoplus/app/data/models/remote/reservations/payment_requirement.dart';
import 'package:immoplus/app/core/error/error_feedback.dart';
import 'package:immoplus/app/core/error/error_context.dart';
import 'package:immoplus/app/data/models/remote/reservations/reservation_model.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:go_router/go_router.dart';
import 'package:immoplus/app/design_system/design_system.dart';
import 'package:immoplus/app/core/config/injection.dart';
import 'package:immoplus/app/core/services/analytics_service.dart';
import 'package:immoplus/app/core/services/crashlytics_service.dart';
import 'package:immoplus/app/data/models/remote/payment/payment_intent_body.dart';
import 'package:immoplus/app/data/models/remote/payment/operator_model.dart';
import 'package:immoplus/app/data/repositories/payment_repository.dart';
import 'package:immoplus/app/data/repositories/residence_repository.dart';
import 'package:immoplus/app/constants/constantes.dart';
import 'package:immoplus/app/features/fast-track-book/reservation_engagement.dart';
import 'package:immoplus/app/features/fast-track-book/reservation_pending_smart.dart';
import 'package:immoplus/app/features/payment_module/bloc/payment_cubit.dart';
import 'package:immoplus/app/features/payment_module/components/paystack/paystack_payment_page.dart';
import 'package:immoplus/app/features/payment_module/components/paystack/pending_paystack_store.dart';
import 'package:immoplus/app/features/payment_module/paiement_status_page.dart';
import 'package:immoplus/app/features/payment_module/stripe_result_route.dart';
import 'package:immoplus/app/features/payment_module/utils/payment_adapter.dart';
import 'package:immoplus/app/features/payment_module/widgets/payment_gallery.dart';
import 'package:immoplus/app/features/payment_module/widgets/payment_summary_skeleton.dart';
import 'package:immoplus/app/features/referral/data/referral_models.dart';
import 'package:immoplus/app/features/referral/widgets/referral_promo_code_section.dart';
import 'package:immoplus/app/widgets/operator_payment.dart';
import 'package:iconsax/iconsax.dart';

class OperatorsSelectorPage extends StatefulWidget {
  const OperatorsSelectorPage({super.key, required this.paymentPageAdapter});
  static String name = 'operators_selector';
  final PaymentPageAdapter paymentPageAdapter;
  @override
  State<OperatorsSelectorPage> createState() => _OperatorsSelectorPageState();
}

class _OperatorsSelectorPageState extends State<OperatorsSelectorPage> {
  bool _isLoading = false;
  OperatorModel? _selected;

  PaymentSummary? _summary;
  late int _amount = widget.paymentPageAdapter.amount;
  bool _summaryLoading = false;
  PendingPaystackPayment? _pendingPaystack;
  ReferralValidationResult? _promoValidation;

  bool get _supportsPromoCode =>
      widget.paymentPageAdapter.collection == ProductType.reservations.name;

  String? get _appliedPromoCode =>
      _promoValidation?.valid == true ? _promoValidation?.code : null;

  int get _effectiveAmount {
    final promo = _promoValidation;
    if (promo != null && promo.valid && promo.amountAfterDiscount > 0) {
      return promo.amountAfterDiscount;
    }
    return _amount;
  }

  @override
  void initState() {
    super.initState();
    _summary = widget.paymentPageAdapter.summary;
    if (_summary == null &&
        widget.paymentPageAdapter.collection == ProductType.reservations.name) {
      _loadSummary();
    }
    _checkPendingPaystack();
  }

  Future<void> _checkPendingPaystack() async {
    final pending = await PendingPaystackStore.getPending(
      collection: widget.paymentPageAdapter.collection,
      itemId: widget.paymentPageAdapter.itemId,
    );
    if (!mounted) return;
    setState(() => _pendingPaystack = pending);
  }

  /// Certains points d'entrée n'ont que l'id de la réservation : on récupère
  /// ses détails pour afficher le résumé. En cas d'échec, la page reste
  /// utilisable sans résumé.
  Future<void> _loadSummary() async {
    setState(() => _summaryLoading = true);
    try {
      final response = await getIt<ResidenceRepository>()
          .getReservation(id: widget.paymentPageAdapter.itemId);
      final summary = PaymentSummary.fromReservation(response.data);
      final amount = response.data.montantAPayer.toInt();
      widget.paymentPageAdapter.summary = summary;
      if (amount > 0) widget.paymentPageAdapter.amount = amount;
      if (!mounted) return;
      setState(() {
        _summary = summary;
        if (amount > 0) _amount = amount;
      });
    } catch (e, stack) {
      getIt<CrashlyticsService>().recordNonFatalError(
        exception: e,
        stackTrace: stack,
        screen: 'OperatorsSelectorPage',
        feature: 'payment_summary',
        errorType: 'PaymentSummaryLoadException',
      );
    } finally {
      if (mounted) setState(() => _summaryLoading = false);
    }
  }

  void _onPay() {
    final operator = _selected;
    if (operator == null) {
      EasyLoading.showToast('Choisissez un moyen de paiement.');
      return;
    }
    context.read<PaymentCubit>().init();
    OrderPaymentController.selectedOperator = operator;
    widget.paymentPageAdapter.promoCode = _appliedPromoCode;
    widget.paymentPageAdapter.amount = _effectiveAmount;
    getIt<AnalyticsService>().logAddPaymentInfo(
      paymentType: operator.value,
      value: _effectiveAmount.toDouble(),
      itemId: widget.paymentPageAdapter.itemId,
    );

    if (operator.value == 'paystack_card') {
      _payWithPaystack();
    } else if (operator.value == 'visa_card') {
      _payWithStripe();
    } else {
      context.pushNamed(
        PaiementStatusPage.name,
        extra: widget.paymentPageAdapter,
      );
    }
  }

  Future<void> _payWithPaystack({String? initialPendingReference}) async {
    if (_isLoading) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PaystackPaymentPage(
          paymentPageAdapter: widget.paymentPageAdapter,
          promoCode: _appliedPromoCode,
          initialPendingReference: initialPendingReference,
        ),
      ),
    );
    if (mounted) {
      _checkPendingPaystack();
    }
  }

  Future<void> _payWithStripe() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);

    try {
      final model = await PaymentRepository().intent(
        body: PaymentIntentBody(
          collection: widget.paymentPageAdapter.collection,
          itemId: widget.paymentPageAdapter.itemId,
          paymentMethod: OrderPaymentController.selectedOperator.value,
          paymentCredentials: '',
          promoCode: _appliedPromoCode,
        ),
      );

      final clientSecret = model.data.stripeClientSecret ?? '';
      if (clientSecret.isEmpty) {
        EasyLoading.showToast("Impossible d'initialiser le paiement.");
        return;
      }

      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: clientSecret,
          merchantDisplayName: 'ImmoPlus',
          style: ThemeMode.light,
        ),
      );

      await Stripe.instance.presentPaymentSheet();

      ReservationEngagementFrame.onPaymentCompleted();
      if (widget.paymentPageAdapter.collection ==
              ProductType.reservations.name ||
          widget.paymentPageAdapter.collection ==
              ProductType.reverse_searches.name) {
        ReservationPendingBanner.onPaymentConfirmed(model.data.id);
      }

      if (!mounted) {
        return;
      }
      context.push(StripeResultRoute.path, extra: model.data);
    } on StripeException catch (e, stack) {
      if (e.error.code != FailureCode.Canceled) {
        EasyLoading.showToast(
          e.error.localizedMessage ?? 'Le paiement a échoué.',
        );
        getIt<CrashlyticsService>().recordNonFatalError(
          exception: e,
          stackTrace: stack,
          screen: 'OperatorsSelectorPage',
          feature: 'payment_stripe',
          errorType: 'StripePaymentSheetException',
          reason: e.error.localizedMessage,
          additionalContext: {
            'failure_code': e.error.code.name,
          },
        );
      }
    } catch (e, stack) {
      if (!ErrorFeedback.show(e, context: ErrorContext.paymentInitiation)) {
        EasyLoading.showToast("Une erreur s'est produite.");
      }
      getIt<CrashlyticsService>().recordNonFatalError(
        exception: e,
        stackTrace: stack,
        screen: 'OperatorsSelectorPage',
        feature: 'payment_stripe',
        errorType: 'PaymentSheetUnexpectedException',
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  static String _group(int value, String separator) {
    return value.toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (_) => separator,
        );
  }

  @override
  Widget build(BuildContext context) {
    final amount = _amount;
    final payableAmount = _effectiveAmount;
    final summary = _summary;

    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        surfaceTintColor: AppColors.white,
        elevation: 0,
        title: const Text('Moyen de paiement'),
        titleTextStyle: Theme.of(context).textTheme.headlineSmall,
        leading: BackButton(color: AppColors.black),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_summaryLoading && summary == null)
                      const PaymentSummarySkeleton(),
                    if (summary != null) ...[
                      if (summary.imageIds.isNotEmpty)
                        PaymentGallery(imageIds: summary.imageIds),
                      if (summary.imageIds.isNotEmpty)
                        const SizedBox(height: 20),
                      _buildHeader(summary),
                      const SizedBox(height: 20),
                    ],
                    _buildTotalCard(summary, amount),
                    const SizedBox(height: 16),
                    if (summary?.requirement?.isDeposit == true) ...[
                      _buildRequirementBreakdown(summary!.requirement!),
                      const SizedBox(height: 16),
                    ],
                    // Affichage temporairement désactivé : le message
                    // `protectionMessage` renvoyé par le serveur sera
                    // réactivé lorsque son contenu sera finalisé.
                    // _buildNotice(
                    //   _protectionMessage(summary) ?? _secureNoticeText,
                    // ),
                    _buildNotice(_secureNoticeText),
                    if (_pendingPaystack != null) ...[
                      const SizedBox(height: 14),
                      _buildPendingPaystackBanner(_pendingPaystack!),
                    ],
                    if (_supportsPromoCode) ...[
                      const SizedBox(height: 20),
                      ReferralPromoCodeSection(
                        reservationAmount: amount,
                        initialCode: widget.paymentPageAdapter.promoCode,
                        onValidationChanged: (result) {
                          setState(() => _promoValidation = result);
                        },
                      ),
                    ],
                    const SizedBox(height: 24),
                    Text(
                      'Payer avec',
                      style: AppTypography.font(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.slate900,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _buildOperatorGrid(),
                    // if (_protectionMessage(summary) != null) ...[
                    //   const SizedBox(height: 16),
                    //   _buildNotice(_secureNoticeText),
                    // ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: SizedBox(
                width: double.infinity,
                height: 58,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _onPay,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.white,
                    disabledBackgroundColor:
                        AppColors.primary.withValues(alpha: 0.6),
                    elevation: 0,
                    shape: const StadiumBorder(),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          'Payer ${_group(payableAmount, '.')} F',
                          style: AppTypography.font(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.white,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(PaymentSummary summary) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                summary.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.font(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.slate900,
                ),
              ),
              if (summary.subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  summary.subtitle!,
                  style: AppTypography.font(
                    fontSize: 14,
                    color: AppColors.slate500,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (summary.badge != null) ...[
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              summary.badge!,
              style: AppTypography.font(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTotalCard(PaymentSummary? summary, int amount) {
    final dates = summary?.dateRange;
    final reference = summary?.reference;
    // Acompte : la carte rappelle le total du séjour ; le montant dû
    // maintenant est détaillé juste dessous et sur le bouton.
    final requirement = summary?.requirement;
    final isDeposit = requirement?.isDeposit == true;
    final label = isDeposit ? 'TOTAL DU SÉJOUR' : 'TOTAL À PAYER';
    final shownAmount = isDeposit ? requirement!.totalAmount.toInt() : amount;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.gray200, width: 1.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (dates != null)
                  Text(
                    dates,
                    style: AppTypography.font(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.slate900,
                    ),
                  ),
                if (reference != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Réf. $reference',
                    style: AppTypography.font(
                      fontSize: 12,
                      color: AppColors.slate500,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                label,
                style: AppTypography.font(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: AppColors.slate500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${_group(shownAmount, ' ')} FCFA',
                style: AppTypography.font(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static const _secureNoticeText =
      'Paiement sécurisé. Un problème ? Notre équipe vous '
      'accompagne pour votre demande de remboursement.';

  // String? _protectionMessage(PaymentSummary? summary) {
  //   final message = summary?.requirement?.protectionMessage.trim() ?? '';
  //   return message.isEmpty ? null : message;
  // }

  /// Détail de l'acompte : total du séjour, dû maintenant, reste à régler.
  Widget _buildRequirementBreakdown(PaymentRequirement requirement) {
    final percent = requirement.requirement.depositPercent;
    Widget row(String label, int value, {bool strong = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: AppTypography.font(
                    fontSize: 14,
                    fontWeight: strong ? FontWeight.w700 : FontWeight.w400,
                    color: strong ? AppColors.slate900 : AppColors.slate500,
                  ),
                ),
              ),
              Text(
                '${_group(value, ' ')} FCFA',
                style: AppTypography.font(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.slate900,
                ),
              ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        row('Montant total du séjour', requirement.totalAmount.toInt()),
        row('À payer maintenant', requirement.amountDueNow.toInt(),
            strong: true),
        row('Reste à régler', requirement.remainingAmount.toInt()),
        if (percent != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Acompte de $percent %',
              style: AppTypography.font(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildNotice(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.immoFeedbackSuccessSubtle.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.immoFeedbackSuccess.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.check,
              size: 16,
              color: AppColors.immoFeedbackSuccess,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              text,
              style: AppTypography.font(
                fontSize: 13,
                height: 1.4,
                color: AppColors.slate500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingPaystackBanner(PendingPaystackPayment pending) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        OrderPaymentController.selectedOperator =
            OrderPaymentController.paystackCardOperator;
        _payWithPaystack(initialPendingReference: pending.reference);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          children: [
            Icon(Iconsax.card, size: 22, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Paiement par carte en cours',
                    style: AppTypography.font(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.slate900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    pending.isExpired
                        ? 'Touchez pour vérifier le statut final.'
                        : 'Touchez pour vérifier ou reprendre votre paiement.',
                    style: AppTypography.font(
                      fontSize: 12,
                      color: AppColors.slate500,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: AppColors.primary),
          ],
        ),
      ),
    );
  }

  Widget _buildOperatorGrid() {
    final operators = OrderPaymentController.paymentOperatorsItems;
    return Column(
      children: [
        for (var i = 0; i < operators.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Expanded(child: _buildOperatorTile(operators[i])),
                const SizedBox(width: 12),
                Expanded(
                  child: i + 1 < operators.length
                      ? _buildOperatorTile(operators[i + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildOperatorTile(OperatorModel operator) {
    final selected = _selected?.value == operator.value;
    return GestureDetector(
      onTap: _isLoading ? null : () => setState(() => _selected = operator),
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.gray200,
            width: selected ? 2 : 1.5,
          ),
        ),
        child: Row(
          children: [
            if (operator.value == 'paystack_card' || operator.logo.isEmpty)
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Iconsax.card,
                  size: 20,
                  color: AppColors.primary,
                ),
              )
            else
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: CachedNetworkImage(
                  imageUrl: operator.logo,
                  width: 36,
                  height: 36,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => Container(
                    width: 36,
                    height: 36,
                    color: AppColors.gray200,
                  ),
                ),
              ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                operator.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.font(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.slate900,
                ),
              ),
            ),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? AppColors.primary : AppColors.slate500,
                  width: 2,
                ),
              ),
              child: selected
                  ? Center(
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
