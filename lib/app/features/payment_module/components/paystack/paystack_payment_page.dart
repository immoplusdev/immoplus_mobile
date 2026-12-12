import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:iconsax/iconsax.dart';
import 'package:immoplus/app/constants/constantes.dart';
import 'package:immoplus/app/core/config/injection.dart';
import 'package:immoplus/app/core/error/app_error.dart';
import 'package:immoplus/app/core/error/error_context.dart';
import 'package:immoplus/app/core/error/error_feedback.dart';
import 'package:immoplus/app/core/services/crashlytics_service.dart';
import 'package:immoplus/app/data/models/remote/payment/payment_intent_body.dart';
import 'package:immoplus/app/data/models/remote/payment/payment_itent_data.dart';
import 'package:immoplus/app/data/repositories/payment_repository.dart';
import 'package:immoplus/app/design_system/design_system.dart';
import 'package:immoplus/app/features/fast-track-book/reservation_engagement.dart';
import 'package:immoplus/app/features/fast-track-book/reservation_pending_smart.dart';
import 'package:immoplus/app/features/home_page/home_page.dart';
import 'package:immoplus/app/features/payment_module/components/paystack/paystack_checkout_webview_page.dart';
import 'package:immoplus/app/features/payment_module/components/paystack/pending_paystack_store.dart';
import 'package:immoplus/app/features/payment_module/components/shared/payment_success_ticket_view.dart';
import 'package:immoplus/app/features/payment_module/utils/payment_adapter.dart';
import 'package:immoplus/app/features/payment_module/utils/payment_data.dart';
import 'package:immoplus/app/routes/app_router.dart';
import 'package:immoplus/app/utils/utils.dart';
import 'package:immoplus/app/widgets/custom_button.dart';
import 'package:immoplus/app/widgets/custom_button_secondary.dart';

enum _PaystackViewState {
  initializing,
  verifying,
  processingTimeout,
  incomplete,
  failed,
  successful,
  alreadyPaid,
  error,
}

/// Orchestre le parcours complet de paiement par carte bancaire via Paystack :
/// 1. `POST /payments/action/create-payment-intent` (`paymentMethod: "paystack_card"`)
/// 2. Ouverture de `paystackAuthorizationUrl` dans [PaystackCheckoutWebViewPage]
/// 3. `POST /payments/paystack/verify/{reference}` + polling (3 s × 10 max)
/// 4. Affichage du ticket de succès ou de l'état d'échec / reprise.
class PaystackPaymentPage extends StatefulWidget {
  const PaystackPaymentPage({
    super.key,
    required this.paymentPageAdapter,
    this.promoCode,
    this.initialPendingReference,
  });

  final PaymentPageAdapter paymentPageAdapter;
  final String? promoCode;

  /// Si fourni (reprise après crash / retour sur réservation), vérifie
  /// directement cette référence avant de proposer une reprise.
  final String? initialPendingReference;

  @override
  State<PaystackPaymentPage> createState() => _PaystackPaymentPageState();
}

class _PaystackPaymentPageState extends State<PaystackPaymentPage> {
  static const int _maxPollAttempts = 10;
  static const Duration _pollInterval = Duration(seconds: 3);

  final PaymentRepository _paymentRepository = PaymentRepository();

  _PaystackViewState _state = _PaystackViewState.initializing;
  PaymentItentData? _paymentData;
  String? _reference;
  String? _statusMessage;
  bool _isBusy = false;

  String get _collection => widget.paymentPageAdapter.collection;
  String get _itemId => widget.paymentPageAdapter.itemId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.initialPendingReference != null &&
          widget.initialPendingReference!.isNotEmpty) {
        _verifyAndHandle(
          widget.initialPendingReference!,
          closeReason: PaystackWebViewCloseReason.cancelledByUser,
        );
      } else {
        _startOrResumeCheckout();
      }
    });
  }

  /// Crée (ou récupère par idempotence) le checkout Paystack, sauvegarde la
  /// référence localement, ouvre la WebView puis vérifie toujours le statut.
  Future<void> _startOrResumeCheckout() async {
    if (_isBusy) return;
    _isBusy = true;

    if (mounted) {
      setState(() {
        _state = _PaystackViewState.initializing;
        _statusMessage = 'Initialisation du paiement par carte...';
      });
    }

    try {
      final response = await _paymentRepository.intent(
        body: PaymentIntentBody(
          collection: _collection,
          itemId: _itemId,
          paymentMethod: 'paystack_card',
          promoCode: widget.promoCode,
        ),
      );

      final data = response.data;
      _paymentData = data;

      final reference = data.paystackReference ?? '';
      final checkoutUrl =
          data.paystackAuthorizationUrl ?? data.hub2NextAction?.data.url ?? '';

      if (reference.isEmpty || checkoutUrl.isEmpty) {
        if (!mounted) return;
        setState(() {
          _state = _PaystackViewState.error;
          _statusMessage =
              'Paiement par carte indisponible, réessayez ou choisissez un autre moyen.';
        });
        return;
      }

      _reference = reference;
      if (data.amount > 0) {
        widget.paymentPageAdapter.amount = data.amount;
      }

      await PendingPaystackStore.savePending(
        collection: _collection,
        itemId: _itemId,
        reference: reference,
        paymentId: data.id.isNotEmpty ? data.id : null,
        expiresAt: data.expiresAt,
      );

      if (!mounted) return;
      final closeReason = await Navigator.of(context).push<
          PaystackWebViewCloseReason>(
        MaterialPageRoute(
          builder: (_) => PaystackCheckoutWebViewPage(
            authorizationUrl: checkoutUrl,
          ),
        ),
      );

      if (!mounted) return;
      _isBusy = false;
      await _verifyAndHandle(
        reference,
        closeReason: closeReason ?? PaystackWebViewCloseReason.cancelledByUser,
      );
    } catch (e, stack) {
      _handleCreationError(e, stack);
    } finally {
      _isBusy = false;
    }
  }

  void _handleCreationError(Object e, StackTrace stack) {
    getIt<CrashlyticsService>().recordNonFatalError(
      exception: e,
      stackTrace: stack,
      screen: 'PaystackPaymentPage',
      feature: 'payment_paystack',
      errorType: 'PaystackCreateIntentException',
    );

    if (!mounted) return;

    if (e is AppError) {
      final rawMessage = e.message ?? '';
      final msg = rawMessage.toLowerCase();
      final code = (e.code ?? '').toUpperCase();

      if (code == 'PAYMENT_HOLD_NOT_ACTIVE') {
        ErrorFeedback.show(e, context: ErrorContext.paymentInitiation);
        Navigator.of(context).pop();
        return;
      }

      if (e.statusCode == 409 &&
          (msg.contains('déjà été payé') || msg.contains('deja ete paye'))) {
        PendingPaystackStore.clearPending(
            collection: _collection, itemId: _itemId);
        setState(() {
          _state = _PaystackViewState.alreadyPaid;
          _statusMessage =
              rawMessage.isNotEmpty ? rawMessage : 'Cet élément a déjà été payé.';
        });
        return;
      }

      if (e.statusCode == 409 &&
          (msg.contains("n'a pas pu être initialisé") ||
              msg.contains('initialis'))) {
        setState(() {
          _state = _PaystackViewState.error;
          _statusMessage =
              'Paiement par carte indisponible, réessayez ou choisissez un autre moyen.';
        });
        return;
      }

      if ((e.statusCode ?? 0) >= 500) {
        setState(() {
          _state = _PaystackViewState.error;
          _statusMessage =
              'Paiement par carte indisponible, réessayez ou choisissez un autre moyen.';
        });
        return;
      }

      setState(() {
        _state = _PaystackViewState.error;
        _statusMessage = rawMessage.isNotEmpty
            ? rawMessage
            : 'Une erreur est survenue lors de l\'initialisation du paiement.';
      });
      return;
    }

    setState(() {
      _state = _PaystackViewState.error;
      _statusMessage =
          'Paiement par carte indisponible, réessayez ou choisissez un autre moyen.';
    });
  }

  /// Appelle toujours `POST /payments/paystack/verify/{reference}` puis gère le
  /// statut renvoyé par le backend (avec polling 3s × 10 max si `processing`
  /// ou si `payment_required` juste après le callback Paystack).
  Future<void> _verifyAndHandle(
    String reference, {
    required PaystackWebViewCloseReason closeReason,
  }) async {
    if (_isBusy) return;
    _isBusy = true;
    _reference = reference;

    if (mounted) {
      setState(() {
        _state = _PaystackViewState.verifying;
        _statusMessage = 'Paiement en cours de confirmation...';
      });
    }

    try {
      var verified = (await _paymentRepository.verifyPaystack(reference)).data;
      _paymentData = verified;

      var status = verified.paymentStatus.toLowerCase();

      // Polling si `processing`, ou si `payment_required` juste après avoir
      // atteint le callback Paystack (course entre callback et webhook).
      final shouldPoll = status == 'processing' ||
          (status == 'payment_required' &&
              closeReason == PaystackWebViewCloseReason.callbackReached);

      if (shouldPoll) {
        for (var attempt = 1; attempt <= _maxPollAttempts; attempt++) {
          await Future.delayed(_pollInterval);
          if (!mounted) return;

          try {
            // Alterne / utilise verifyPaystack (ou getPayment si id connu en processing)
            if (status == 'processing' && verified.id.isNotEmpty) {
              verified = (await _paymentRepository.getPayment(verified.id)).data;
            } else {
              verified =
                  (await _paymentRepository.verifyPaystack(reference)).data;
            }
            _paymentData = verified;
            status = verified.paymentStatus.toLowerCase();
          } catch (_) {
            // Si Paystack ou le réseau vacille temporairement, on continue le polling.
          }

          if (status == 'successful' || status == 'failed') {
            break;
          }
        }
      }

      if (!mounted) return;
      await _applyStatus(verified, polledToTimeout: shouldPoll);
    } catch (e, stack) {
      getIt<CrashlyticsService>().recordNonFatalError(
        exception: e,
        stackTrace: stack,
        screen: 'PaystackPaymentPage',
        feature: 'payment_paystack',
        errorType: 'PaystackVerifyException',
      );
      if (!mounted) return;
      setState(() {
        _state = _PaystackViewState.error;
        _statusMessage =
            'Impossible de vérifier le paiement pour le moment. Vous pouvez réessayer.';
      });
    } finally {
      _isBusy = false;
    }
  }

  Future<void> _applyStatus(
    PaymentItentData payment, {
    required bool polledToTimeout,
  }) async {
    final status = payment.paymentStatus.toLowerCase();

    if (status == 'successful') {
      await PendingPaystackStore.clearPending(
        collection: _collection,
        itemId: _itemId,
      );
      ReservationEngagementFrame.onPaymentCompleted();
      if (_collection == ProductType.reservations.name ||
          _collection == ProductType.reverse_searches.name) {
        ReservationPendingBanner.onPaymentConfirmed(payment.id);
      }
      if (!mounted) return;
      setState(() {
        _paymentData = payment;
        _state = _PaystackViewState.successful;
      });
      return;
    }

    if (status == 'failed') {
      await PendingPaystackStore.clearPending(
        collection: _collection,
        itemId: _itemId,
      );
      if (!mounted) return;
      setState(() {
        _paymentData = payment;
        _state = _PaystackViewState.failed;
        _statusMessage = 'Le paiement a échoué.';
      });
      return;
    }

    if (status == 'processing' ||
        (status == 'payment_required' && polledToTimeout)) {
      setState(() {
        _paymentData = payment;
        _state = _PaystackViewState.processingTimeout;
        _statusMessage =
            'Votre paiement est en cours de vérification, vous serez notifié.';
      });
      return;
    }

    // payment_required (ex: client a annulé ou fermé la WebView)
    final isExpired = payment.expiresAt != null &&
        DateTime.now().isAfter(payment.expiresAt!);
    if (isExpired) {
      await PendingPaystackStore.clearPending(
        collection: _collection,
        itemId: _itemId,
      );
    }

    if (!mounted) return;
    setState(() {
      _paymentData = payment;
      _state = isExpired
          ? _PaystackViewState.failed
          : _PaystackViewState.incomplete;
      _statusMessage = isExpired
          ? 'La session de paiement a expiré. Vous pouvez relancer un nouveau paiement.'
          : 'Paiement non finalisé.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final canPop = _state != _PaystackViewState.initializing &&
        _state != _PaystackViewState.verifying &&
        _state != _PaystackViewState.successful;

    return PopScope(
      canPop: canPop,
      child: Scaffold(
        backgroundColor: AppColors.white,
        appBar: _state == _PaystackViewState.successful
            ? null
            : AppBar(
                backgroundColor: AppColors.white,
                surfaceTintColor: AppColors.white,
                elevation: 0,
                automaticallyImplyLeading: canPop,
                leading: canPop
                    ? BackButton(color: AppColors.black)
                    : const SizedBox.shrink(),
                title: Text(
                  'Paiement par carte',
                  style: AppTypography.font(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.slate900,
                  ),
                ),
              ),
        body: SafeArea(
          child: _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    switch (_state) {
      case _PaystackViewState.initializing:
      case _PaystackViewState.verifying:
        return _buildLoadingView();
      case _PaystackViewState.successful:
        final payment = _paymentData!;
        final paymentData = PaymentData(
          amount: payment.amount > 0
              ? payment.amount
              : widget.paymentPageAdapter.amount,
          productType: _collection,
          orderID: _itemId,
          extra: widget.paymentPageAdapter.extra,
          child: const SizedBox.shrink(),
        );
        return PaymentSuccessTicketView(
          paymentData: paymentData,
          paymentIntentData: payment,
          phoneNumber: null,
        );
      case _PaystackViewState.incomplete:
        return _buildStatusCard(
          icon: Iconsax.card_remove,
          iconColor: AppColors.amber800,
          iconBg: AppColors.orange50,
          title: 'Paiement non finalisé',
          description:
              'Vous n\'avez pas finalisé le paiement par carte. Vous pouvez reprendre là où vous vous êtes arrêté ou choisir un autre moyen de paiement.',
          primaryLabel: 'Reprendre le paiement',
          onPrimary: _startOrResumeCheckout,
          secondaryLabel: 'Choisir un autre moyen',
          onSecondary: () => Navigator.of(context).pop(),
        );
      case _PaystackViewState.failed:
        return _buildStatusCard(
          icon: Iconsax.close_circle,
          iconColor: AppColors.red600,
          iconBg: AppColors.red600.withValues(alpha: 0.1),
          title: 'Le paiement a échoué',
          description: _statusMessage ??
              'Votre paiement par carte n\'a pas pu aboutir. Aucun montant n\'a été débité.',
          primaryLabel: 'Réessayer',
          onPrimary: _startOrResumeCheckout,
          secondaryLabel: 'Choisir un autre moyen',
          onSecondary: () => Navigator.of(context).pop(),
        );
      case _PaystackViewState.processingTimeout:
        return _buildStatusCard(
          icon: Iconsax.clock,
          iconColor: AppColors.primary,
          iconBg: AppColors.primary.withValues(alpha: 0.1),
          title: 'Vérification en cours',
          description: _statusMessage ??
              'Votre paiement est en cours de vérification, vous serez notifié dès confirmation.',
          primaryLabel: 'Vérifier à nouveau',
          onPrimary: () {
            if (_reference != null && _reference!.isNotEmpty) {
              _verifyAndHandle(
                _reference!,
                closeReason: PaystackWebViewCloseReason.cancelledByUser,
              );
            }
          },
          secondaryLabel: 'Retour à l\'accueil',
          onSecondary: () => AppRouter.router.goNamed(HomePage.name),
        );
      case _PaystackViewState.alreadyPaid:
        return _buildStatusCard(
          icon: Iconsax.tick_circle,
          iconColor: AppColors.immoFeedbackSuccess,
          iconBg: AppColors.immoFeedbackSuccessSubtle,
          title: 'Déjà payé',
          description: _statusMessage ?? 'Cet élément a déjà été payé.',
          primaryLabel: 'Voir la réservation',
          onPrimary: () {
            if (_collection == ProductType.reservations.name) {
              AppRouter.router.go('/payment/$_collection/$_itemId');
            } else {
              AppRouter.router.goNamed(HomePage.name);
            }
          },
          secondaryLabel: 'Retour à l\'accueil',
          onSecondary: () => AppRouter.router.goNamed(HomePage.name),
        );
      case _PaystackViewState.error:
        return _buildStatusCard(
          icon: Iconsax.warning_2,
          iconColor: AppColors.red600,
          iconBg: AppColors.red600.withValues(alpha: 0.1),
          title: 'Paiement indisponible',
          description: _statusMessage ??
              'Paiement par carte indisponible, réessayez ou choisissez un autre moyen.',
          primaryLabel: 'Réessayer',
          onPrimary: _startOrResumeCheckout,
          secondaryLabel: 'Choisir un autre moyen',
          onSecondary: () => Navigator.of(context).pop(),
        );
    }
  }

  Widget _buildLoadingView() {
    final amount = _paymentData?.amount ?? widget.paymentPageAdapter.amount;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 84,
                    height: 84,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(AppColors.primary),
                    ),
                  ),
                  Icon(
                    Iconsax.card,
                    size: 32,
                    color: AppColors.primary,
                  ),
                ],
              ),
            ),
            const Gap(24),
            Text(
              _statusMessage ?? 'Paiement en cours de confirmation...',
              textAlign: TextAlign.center,
              style: AppTypography.font(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.slate900,
              ),
            ),
            if (amount > 0) ...[
              const Gap(8),
              Text(
                Utils.formatCurrency(amount),
                style: AppTypography.font(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
            const Gap(10),
            Text(
              'Veuillez ne pas fermer cette page pendant la vérification.',
              textAlign: TextAlign.center,
              style: AppTypography.font(
                fontSize: 13,
                color: AppColors.immoTextSecondary,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required String description,
    required String primaryLabel,
    required VoidCallback onPrimary,
    String? secondaryLabel,
    VoidCallback? onSecondary,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: iconBg,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 36, color: iconColor),
            ),
            const Gap(20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTypography.font(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.slate900,
              ),
            ),
            const Gap(10),
            Text(
              description,
              textAlign: TextAlign.center,
              style: AppTypography.font(
                fontSize: 14,
                color: AppColors.immoTextSecondary,
                height: 1.45,
              ),
            ),
            const Gap(32),
            CustomButtom(
              text: primaryLabel,
              onClick: onPrimary,
              color: AppColors.primary,
              textColor: AppColors.white,
              buttonHeight: 52,
              borderRadius: BorderRadius.circular(30),
            ),
            if (secondaryLabel != null && onSecondary != null) ...[
              const Gap(12),
              CustomButtonSecondary(
                text: secondaryLabel,
                onClick: onSecondary,
                color: AppColors.primary,
                textColor: AppColors.primary,
                backgroundColor: AppColors.white,
                buttonHeight: 52,
                borderRadius: BorderRadius.circular(30),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
