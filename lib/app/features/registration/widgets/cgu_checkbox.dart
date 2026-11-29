import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gap/gap.dart';
import 'package:immoplus/app/design_system/design_system.dart';

/// Case à cocher stylisée et animée pour l'acceptation des termes et conditions
/// lors de l'inscription.
class CguCheckbox extends StatefulWidget {
  final ValueNotifier<bool> cguNotifier;
  final VoidCallback? onTermsTap;

  const CguCheckbox({
    super.key,
    required this.cguNotifier,
    this.onTermsTap,
  });

  @override
  State<CguCheckbox> createState() => _CguCheckboxState();
}

class _CguCheckboxState extends State<CguCheckbox> {
  bool _isPressed = false;
  TapGestureRecognizer? _termsTapRecognizer;

  @override
  void initState() {
    super.initState();
    _initTermsRecognizer();
  }

  @override
  void didUpdateWidget(covariant CguCheckbox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.onTermsTap != widget.onTermsTap) {
      _termsTapRecognizer?.dispose();
      _termsTapRecognizer = null;
      _initTermsRecognizer();
    }
  }

  void _initTermsRecognizer() {
    if (widget.onTermsTap != null) {
      _termsTapRecognizer = TapGestureRecognizer()..onTap = widget.onTermsTap;
    }
  }

  @override
  void dispose() {
    _termsTapRecognizer?.dispose();
    super.dispose();
  }

  void _toggle() {
    HapticFeedback.selectionClick();
    widget.cguNotifier.value = !widget.cguNotifier.value;
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;

    return ValueListenableBuilder<bool>(
      valueListenable: widget.cguNotifier,
      builder: (BuildContext context, bool value, Widget? child) {
        return AnimatedScale(
          scale: _isPressed ? 0.97 : 1.0,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: value
                  ? primaryColor.withValues(alpha: 0.08)
                  : AppColors.immoBgSurfaceMuted,
              borderRadius: BorderRadius.circular(AppRadii.r12),
              border: Border.all(
                color: value ? primaryColor : AppColors.gray300,
                width: value ? 1.5 : 1.0,
              ),
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadii.r12),
              child: InkWell(
                onTap: _toggle,
                onHighlightChanged: (highlighted) {
                  if (_isPressed != highlighted) {
                    setState(() => _isPressed = highlighted);
                  }
                },
                borderRadius: BorderRadius.circular(AppRadii.r12),
                splashColor: primaryColor.withValues(alpha: 0.12),
                highlightColor: primaryColor.withValues(alpha: 0.06),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _StyledCheckboxBox(
                        checked: value,
                        primaryColor: primaryColor,
                      ),
                      const Gap(12),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            style: AppTypography.bodyMedium.copyWith(
                              fontSize: 13.5,
                              height: 1.4,
                              color: AppColors.immoTextPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                            children: [
                              const TextSpan(
                                text: 'Cochez la case pour accepter les ',
                              ),
                              TextSpan(
                                text: 'termes et conditions',
                                recognizer: _termsTapRecognizer,
                                style: TextStyle(
                                  color: primaryColor,
                                  fontWeight: FontWeight.w700,
                                  decoration: TextDecoration.underline,
                                  decorationColor: primaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StyledCheckboxBox extends StatelessWidget {
  const _StyledCheckboxBox({
    required this.checked,
    required this.primaryColor,
  });

  final bool checked;
  final Color primaryColor;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: checked ? primaryColor : Colors.white,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: checked ? primaryColor : primaryColor.withValues(alpha: 0.55),
          width: 2,
        ),
        boxShadow: checked
            ? [
                BoxShadow(
                  color: primaryColor.withValues(alpha: 0.25),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ]
            : const [],
      ),
      child: Center(
        child: AnimatedScale(
          scale: checked ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutBack,
          child: const Icon(
            Icons.check_rounded,
            size: 16,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
