import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:immoplus/app/design_system/design_system.dart';
import 'package:immoplus/app/features/referral/data/referral_models.dart';
import 'package:immoplus/app/features/referral/data/referral_repository.dart';

/// Section « Code promo » (parrainage client) sur l'écran de paiement d'une réservation.
///
/// Appelle `POST /v2/referrals/validate` avec `{ code, reservationAmount }`
/// et remonte le résultat validé (ou `null` si retiré / invalide) au parent.
class ReferralPromoCodeSection extends StatefulWidget {
  const ReferralPromoCodeSection({
    super.key,
    required this.reservationAmount,
    required this.onValidationChanged,
    this.initialCode,
  });

  final int reservationAmount;
  final ValueChanged<ReferralValidationResult?> onValidationChanged;
  final String? initialCode;

  @override
  State<ReferralPromoCodeSection> createState() =>
      _ReferralPromoCodeSectionState();
}

class _ReferralPromoCodeSectionState extends State<ReferralPromoCodeSection> {
  static const Color _kBrandBlue = Color(0xFF213EEB);
  static const Color _kValidColor = Color(0xFF16A34A);
  static const Color _kValidBg = Color(0xFFECFDF5);
  static const Color _kInvalidColor = Color(0xFFDC2626);
  static const Color _kInvalidBg = Color(0xFFFEF2F2);
  static const Color _kBorderNeutral = Color(0xFFDDE1EA);
  static const Color _kTitleColor = Color(0xFF121826);
  static const Color _kMutedColor = Color(0xFF6B7280);

  final TextEditingController _controller = TextEditingController();
  final ReferralRepository _repository = ReferralRepository();

  bool _isLoading = false;
  ReferralValidationResult? _result;
  bool _isExpanded = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialCode?.trim();
    if (initial != null && initial.isNotEmpty) {
      _controller.text = initial;
      _isExpanded = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _applyCode();
      });
    }
  }

  @override
  void didUpdateWidget(covariant ReferralPromoCodeSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reservationAmount != widget.reservationAmount &&
        _result?.valid == true &&
        widget.reservationAmount > 0) {
      _applyCode();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _formatSpaced(int value) {
    return value.toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (_) => ' ',
        );
  }

  Future<void> _applyCode() async {
    final code = _controller.text.trim().toUpperCase();
    if (code.isEmpty || _isLoading) return;

    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);

    try {
      final result = await _repository.validateCode(
        code: code,
        reservationAmount: widget.reservationAmount,
      );
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _result = result;
      });
      widget.onValidationChanged(result.valid ? result : null);
    } catch (_) {
      if (!mounted) return;
      final fallback = ReferralValidationResult.invalid(
        code: code,
        reason: 'VALIDATION_ERROR',
      );
      setState(() {
        _isLoading = false;
        _result = fallback;
      });
      widget.onValidationChanged(null);
    }
  }

  void _removeCode() {
    FocusScope.of(context).unfocus();
    _controller.clear();
    setState(() {
      _isLoading = false;
      _result = null;
    });
    widget.onValidationChanged(null);
  }

  @override
  Widget build(BuildContext context) {
    final isApplied = _result?.valid == true;
    final isInvalid = _result != null && !_result!.valid;
    final hasText = _controller.text.trim().isNotEmpty;

    final Color borderColor = isApplied
        ? _kValidColor
        : isInvalid
            ? _kInvalidColor
            : _kBorderNeutral;
    final Color fillColor = isApplied
        ? _kValidBg
        : isInvalid
            ? _kInvalidBg
            : AppColors.white;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _isExpanded = !_isExpanded),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: _isExpanded ? AppColors.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color:
                          AppColors.primary.withOpacity(_isExpanded ? 1 : 0.4),
                      width: 1.6,
                    ),
                  ),
                  child: _isExpanded
                      ? const Icon(
                          Icons.check_rounded,
                          size: 15,
                          color: AppColors.white,
                        )
                      : null,
                ),
                const SizedBox(width: 10),
                Text(
                  "J'ai un code promo",
                  style: AppTypography.font(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.immoTextSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_isExpanded) ...[
          const SizedBox(height: 8),
          if (isApplied || isInvalid || hasText)
            Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onTap: _removeCode,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    'Retirer le code',
                    style: AppTypography.font(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _kInvalidColor,
                    ),
                  ),
                ),
              ),
            ),
          Container(
            height: 52,
            decoration: BoxDecoration(
              color: fillColor,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: borderColor,
                width: (isApplied || isInvalid) ? 1.5 : 1,
              ),
            ),
            padding: const EdgeInsets.only(left: 18, right: 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    readOnly: isApplied,
                    textCapitalization: TextCapitalization.characters,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) {
                      if (!isApplied) _applyCode();
                    },
                    onChanged: (_) {
                      if (_result != null) {
                        setState(() => _result = null);
                        widget.onValidationChanged(null);
                      } else {
                        setState(() {});
                      }
                    },
                    style: AppTypography.font(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: _kTitleColor,
                    ),
                    decoration: InputDecoration(
                      hintText: 'AMINA-7K2Q',
                      hintStyle: AppTypography.font(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w400,
                        color: const Color(0xFFB5B9C4),
                      ),
                      filled: false,
                      fillColor: Colors.transparent,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                      isCollapsed: true,
                    ),
                  ),
                ),
                if (isApplied)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: _kValidColor,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Appliqué',
                          style: AppTypography.font(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: _kValidColor,
                          ),
                        ),
                      ],
                    ),
                  )
                else if (hasText || isInvalid)
                  SizedBox(
                    height: 38,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _applyCode,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _kBrandBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        shape: const StadiumBorder(),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              'Appliquer',
                              style: AppTypography.font(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
              ],
            ),
          ),
          if (isApplied && _result != null) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.check_rounded,
                    size: 15,
                    color: _kValidColor,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Code parrainage : ${_result!.discountRatePercent > 0 ? _result!.discountRatePercent : 15} % de réduction sur ta réservation.',
                    style: AppTypography.font(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: _kValidColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buildPriceBreakdown(_result!),
          ] else if (isInvalid) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.cancel_outlined,
                    size: 15,
                    color: _kInvalidColor,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    "Ce code est invalide, désactivé ou personnel. Aucune réduction n'est appliquée.",
                    style: AppTypography.font(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: _kInvalidColor,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildPriceBreakdown(ReferralValidationResult result) {
    final before = result.amountBeforeDiscount > 0
        ? result.amountBeforeDiscount
        : widget.reservationAmount;
    final discount = result.discountAmount;
    final after = result.amountAfterDiscount > 0
        ? result.amountAfterDiscount
        : (before - discount).clamp(0, before);
    final rate =
        result.discountRatePercent > 0 ? result.discountRatePercent : 15;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _breakdownRow(
          label: 'Montant initial',
          value: '${_formatSpaced(before)} F',
        ),
        const SizedBox(height: 8),
        _breakdownRow(
          label: 'Remise parrainage ($rate %)',
          value: '- ${_formatSpaced(discount)} F',
          valueColor: _kValidColor,
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 10),
          child: Divider(height: 1, color: Color(0xFFE5E7EB)),
        ),
        _breakdownRow(
          label: 'Montant à payer',
          value: '${_formatSpaced(after)} F',
          isBold: true,
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(
                Iconsax.shield_tick,
                size: 15,
                color: _kBrandBlue,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Le prix final est calculé et confirmé par Immo Plus au moment du paiement.',
                style: AppTypography.font(
                  fontSize: 11.5,
                  height: 1.35,
                  color: _kMutedColor,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _breakdownRow({
    required String label,
    required String value,
    Color? valueColor,
    bool isBold = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTypography.font(
            fontSize: isBold ? 15 : 13.5,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
            color: isBold ? _kTitleColor : _kMutedColor,
          ),
        ),
        Text(
          value,
          style: AppTypography.font(
            fontSize: isBold ? 16 : 13.5,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
            color: valueColor ?? _kTitleColor,
          ),
        ),
      ],
    );
  }
}
