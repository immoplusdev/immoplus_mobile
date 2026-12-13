import 'package:flutter/material.dart';
import 'package:immoplus/app/design_system/design_system.dart';
import 'package:immoplus/app/features/imatch_v2/data/imatch_v2_models.dart';

/// Sheet réutilisable pour les champs de type `INTEGER` (ex: voyageurs 1..20).
class ImatchIntegerSheet extends StatefulWidget {
  final String title;
  final String? subtitle;
  final int initialValue;
  final int min;
  final int max;
  final String unitSingular;
  final String unitPlural;

  const ImatchIntegerSheet({
    super.key,
    required this.title,
    this.subtitle,
    required this.initialValue,
    this.min = 1,
    this.max = 20,
    this.unitSingular = 'personne',
    this.unitPlural = 'personnes',
  });

  static Future<int?> show(
    BuildContext context, {
    String title = 'Combien de voyageurs ?',
    String? subtitle,
    required int initialValue,
    int min = 1,
    int max = 20,
    String unitSingular = 'personne',
    String unitPlural = 'personnes',
  }) {
    return showModalBottomSheet<int>(
      context: context,
      useRootNavigator: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ImatchIntegerSheet(
        title: title,
        subtitle: subtitle,
        initialValue: initialValue.clamp(min, max),
        min: min,
        max: max,
        unitSingular: unitSingular,
        unitPlural: unitPlural,
      ),
    );
  }

  @override
  State<ImatchIntegerSheet> createState() => _ImatchIntegerSheetState();
}

class _ImatchIntegerSheetState extends State<ImatchIntegerSheet> {
  late int _value;

  @override
  void initState() {
    super.initState();
    _value = widget.initialValue.clamp(widget.min, widget.max);
  }

  @override
  Widget build(BuildContext context) {
    final unit = _value > 1 ? widget.unitPlural : widget.unitSingular;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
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
            const SizedBox(height: 18),
            Text(
              widget.title,
              style: AppTypography.font(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: AppColors.black,
              ),
            ),
            if (widget.subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                widget.subtitle!,
                style: AppTypography.font(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
            const SizedBox(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$_value',
                      style: AppTypography.font(
                        fontSize: 48,
                        fontWeight: FontWeight.w700,
                        color: AppColors.black,
                      ),
                    ),
                    Text(
                      unit,
                      style: AppTypography.font(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    _StepperCircleButton(
                      icon: Icons.remove,
                      enabled: _value > widget.min,
                      onTap: () => setState(() => _value--),
                    ),
                    const SizedBox(width: 14),
                    _StepperCircleButton(
                      icon: Icons.add,
                      enabled: _value < widget.max,
                      onTap: () => setState(() => _value++),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(_value),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.immoBrandPrimary,
                  foregroundColor: AppColors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(26),
                  ),
                ),
                child: Text(
                  'Confirmer ($_value $unit)',
                  style: AppTypography.font(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.white,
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

class _StepperCircleButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  const _StepperCircleButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: enabled ? const Color(0xFFEEF1FF) : Colors.grey.shade100,
          border: Border.all(
            color: enabled
                ? AppColors.immoBrandPrimary.withValues(alpha: 0.4)
                : Colors.grey.shade300,
          ),
        ),
        child: Icon(
          icon,
          color: enabled ? AppColors.immoBrandPrimary : Colors.grey.shade400,
        ),
      ),
    );
  }
}

/// Sheet réutilisable générique pour les champs `SELECT` à options fixes.
class ImatchSelectSheet extends StatelessWidget {
  final String title;
  final List<JourneyFieldOption> options;
  final String? selectedValue;

  const ImatchSelectSheet({
    super.key,
    required this.title,
    required this.options,
    this.selectedValue,
  });

  static Future<JourneyFieldOption?> show(
    BuildContext context, {
    required String title,
    required List<JourneyFieldOption> options,
    String? selectedValue,
  }) {
    return showModalBottomSheet<JourneyFieldOption>(
      context: context,
      useRootNavigator: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ImatchSelectSheet(
        title: title,
        options: options,
        selectedValue: selectedValue,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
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
              title,
              style: AppTypography.font(
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: options.length,
                separatorBuilder: (_, __) => Divider(
                  height: 1,
                  color: Colors.grey.shade200,
                ),
                itemBuilder: (context, index) {
                  final opt = options[index];
                  final isSelected = opt.value == selectedValue;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      opt.label,
                      style: AppTypography.font(
                        fontSize: 15,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: isSelected
                            ? AppColors.immoBrandPrimary
                            : AppColors.black,
                      ),
                    ),
                    trailing: isSelected
                        ? Icon(Icons.check,
                            color: AppColors.immoBrandPrimary)
                        : null,
                    onTap: () => Navigator.of(context).pop(opt),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
