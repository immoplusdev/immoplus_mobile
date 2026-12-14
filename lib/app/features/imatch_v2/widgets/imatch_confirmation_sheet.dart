import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:immoplus/app/constants/constantes.dart';
import 'package:immoplus/app/core/config/injection.dart';
import 'package:immoplus/app/core/network/utils/session_manager.dart';
import 'package:immoplus/app/design_system/design_system.dart';
import 'package:immoplus/app/features/authentification/authentification_page.dart';
import 'package:immoplus/app/features/imatch_v2/data/imatch_v2_models.dart';
import 'package:immoplus/app/features/imatch_v2/logic/imatch_cubit.dart';
import 'package:immoplus/app/features/imatch_v2/widgets/fields/imatch_dynamic_field_helper.dart';
import 'package:immoplus/app/features/payment_module/operators_selector_page.dart';
import 'package:immoplus/app/features/payment_module/utils/payment_adapter.dart';

/// Sheet "C'est libre pour vous." affichée après un swipe droite ou clic sur ♡.
///
/// - Utilise directement les données déjà présentes dans `ImatchCardModel`
///   (aucun appel supplémentaire).
/// - Au clic sur "Payer", vérifie le JWT (invite → connexion), puis ouvre
///   `OperatorsSelectorPage` en mode Imatch V2 qui appellera
///   `POST /v2/reverse-searches/sessions/:sessionId/cards/:listingId/payment`.
/// - Au retour depuis la page paiement, affiche le bandeau jaune
///   "Logement bloqué pour vous" avec le compte à rebours calculé depuis
///   `paymentExpiresAt`.
class ImatchConfirmationSheet extends StatefulWidget {
  final ImatchCardModel card;
  final String sessionId;
  final ImatchPaymentResult? initialHold;

  const ImatchConfirmationSheet({
    super.key,
    required this.card,
    required this.sessionId,
    this.initialHold,
  });

  /// Retourne `true` si l'utilisateur a cliqué "Continuez à explorer".
  static Future<bool?> show(
    BuildContext context, {
    required ImatchCardModel card,
    required String sessionId,
    ImatchPaymentResult? initialHold,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => ImatchConfirmationSheet(
        card: card,
        sessionId: sessionId,
        initialHold: initialHold,
      ),
    );
  }

  @override
  State<ImatchConfirmationSheet> createState() =>
      _ImatchConfirmationSheetState();
}

class _ImatchConfirmationSheetState extends State<ImatchConfirmationSheet> {
  ImatchPaymentResult? _activeHold;
  Timer? _countdownTimer;
  Duration _remaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    if (widget.initialHold != null && widget.initialHold!.hasActiveHold) {
      _setHold(widget.initialHold!);
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _setHold(ImatchPaymentResult hold) {
    _countdownTimer?.cancel();
    setState(() {
      _activeHold = hold;
      _updateRemaining();
    });
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _updateRemaining();
    });
  }

  void _updateRemaining() {
    final expiresAt = _activeHold?.paymentExpiresAt;
    if (expiresAt == null) {
      setState(() => _remaining = Duration.zero);
      _countdownTimer?.cancel();
      return;
    }
    final diff = expiresAt.difference(DateTime.now());
    if (diff.isNegative || diff.inSeconds <= 0) {
      setState(() {
        _remaining = Duration.zero;
        _activeHold = null;
      });
      _countdownTimer?.cancel();
    } else {
      setState(() => _remaining = diff);
    }
  }

  String _formatCountdown(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) {
      final hours = d.inHours.toString().padLeft(2, '0');
      return '$hours:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  Future<void> _onPayTap() async {
    final sessionManager = getIt<SessionManager>();
    if (sessionManager.currentUser == null) {
      await context.pushNamed(AuthenticationPage.name);
      if (!mounted) return;
      if (sessionManager.currentUser == null) return;
    }

    final card = widget.card;
    final cubit = context.read<ImatchCubit>();
    final stayLocation = [
      card.location.city,
      if (card.location.district != null &&
          card.location.district!.isNotEmpty &&
          card.location.district!.toLowerCase() !=
              card.location.city.toLowerCase())
        card.location.district!,
    ].join(' ');

    final adapter = PaymentPageAdapter(
      itemId: _activeHold?.reservationId ?? card.listingId,
      collection: ProductType.reservations.name,
      amount: _activeHold?.amountDue ?? card.pricing.total,
      summary: PaymentSummary(
        title: card.title,
        subtitle: stayLocation.isNotEmpty ? stayLocation : null,
        badge:
            '${card.pricing.nights} nuit${card.pricing.nights > 1 ? 's' : ''}',
        imageIds: card.imageUrls,
      ),
      imatchSessionId: widget.sessionId,
      imatchListingId: card.listingId,
      onImatchPaymentInitialized: (ImatchPaymentResult result) {
        cubit.recordPaymentHold(card.listingId, result);
        if (mounted && result.hasActiveHold) {
          _setHold(result);
        }
      },
    );

    await context.pushNamed(OperatorsSelectorPage.name, extra: adapter);

    // Au retour de la page paiement, vérifier si un hold est actif
    if (!mounted) return;
    final hold = cubit.state.holdFor(card.listingId);
    if (hold != null && hold.hasActiveHold) {
      _setHold(hold);
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final totalAmount = _activeHold?.amountDue ?? card.pricing.total;
    final stayLocation = [
      card.location.city,
      if (card.location.district != null &&
          card.location.district!.isNotEmpty &&
          card.location.district!.toLowerCase() !=
              card.location.city.toLowerCase())
        card.location.district!,
    ].join(' ');

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              "C'est libre pour vous.",
              style: AppTypography.font(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF1FF),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    card.availability.label.isNotEmpty
                        ? card.availability.label
                        : 'Disponible',
                    style: AppTypography.font(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.immoBrandPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    card.availability.confirmedAgoLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.font(
                      fontSize: 12,
                      color: const Color(0xFF8A909E),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              card.title,
              style: AppTypography.font(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF171B26),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              "${card.title}\nLe propriétaire a confirmé ces dates. Payez, c'est réservé aucune validation à attendre.",
              style: AppTypography.font(
                fontSize: 14,
                height: 1.45,
                color: const Color(0xFF7B8190),
              ),
            ),
            const SizedBox(height: 18),

            // Carte récapitulative
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE7E9F0)),
              ),
              child: Column(
                children: [
                  _SummaryRow(
                    label: 'Séjour',
                    value: stayLocation.isNotEmpty ? stayLocation : card.location.city,
                    isBold: true,
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 11),
                    child: Divider(height: 1, color: Color(0xFFF0F1F5)),
                  ),
                  _SummaryRow(
                    label: 'Nuitée',
                    value:
                        '${ImatchDynamicFieldHelper.formatAmountSpace(card.pricing.nightly)} F',
                    isBold: true,
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 11),
                    child: Divider(height: 1, color: Color(0xFFF0F1F5)),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total · ${card.pricing.nights} nuit${card.pricing.nights > 1 ? 's' : ''}',
                        style: AppTypography.font(
                          fontSize: 13.5,
                          color: const Color(0xFF6B7280),
                        ),
                      ),
                      Text(
                        '${ImatchDynamicFieldHelper.formatAmountSpace(totalAmount)} F',
                        style: AppTypography.font(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF171B26),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Garantie Immo+
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFACE6D1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Garantie Immo+',
                    style: AppTypography.font(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF0A4D3C),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "L'hôte accuse réception sous 10 min. Sinon : remboursement automatique et un autre logement confirmé vous est proposé.",
                    style: AppTypography.font(
                      fontSize: 12.5,
                      height: 1.38,
                      color: const Color(0xFF0A4D3C),
                    ),
                  ),
                ],
              ),
            ),

            // Bandeau jaune "Logement bloqué pour vous" + compte à rebours
            if (_activeHold != null && _remaining.inSeconds > 0) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF0C8),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Logement bloqué pour vous',
                      style: AppTypography.font(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFC57B00),
                      ),
                    ),
                    Text(
                      _formatCountdown(_remaining),
                      style: AppTypography.font(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFC57B00),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _onPayTap,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.immoBrandPrimary,
                  foregroundColor: AppColors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
                child: Text(
                  'Payer ${ImatchDynamicFieldHelper.formatAmountDot(totalAmount)} F',
                  style: AppTypography.font(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(
                  'Continuez à explorer',
                  style: AppTypography.font(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF6B7280),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isBold;

  const _SummaryRow({
    required this.label,
    required this.value,
    this.isBold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTypography.font(
            fontSize: 13.5,
            color: const Color(0xFF6B7280),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.font(
              fontSize: 14,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
              color: const Color(0xFF171B26),
            ),
          ),
        ),
      ],
    );
  }
}
