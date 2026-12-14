import 'package:flutter/material.dart';
import 'package:immoplus/app/design_system/design_system.dart';
import 'package:immoplus/app/features/imatch_v2/data/imatch_v2_models.dart';
import 'package:immoplus/app/features/imatch_v2/widgets/fields/imatch_integer_sheet.dart';
import 'package:immoplus/app/features/imatch_v2/widgets/fields/imatch_location_sheet.dart';
import 'package:immoplus/app/features/suggest/widgets/budget_selection_sheet.dart';
import 'package:immoplus/app/features/suggest/widgets/date_selection_sheet.dart';
import 'package:intl/intl.dart';

/// Badge interactif dans la phrase dynamique (ex: `Cocody`, `26 au 28 oct.`,
/// `3 personnes`, `40 et 80 000 F`) fidèle à la maquette Figma.
class ImatchSentenceChip extends StatelessWidget {
  final String text;
  final bool isPlaceholder;
  final VoidCallback onTap;

  const ImatchSentenceChip({
    super.key,
    required this.text,
    this.isPlaceholder = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFC5CEFF),
          borderRadius: BorderRadius.circular(14),
          border: const Border(
            bottom: BorderSide(
              color: Color(0xFF2843F7),
              width: 2.2,
            ),
          ),
        ),
        child: Text(
          text,
          style: AppTypography.font(
            fontSize: 25,
            fontWeight: FontWeight.w700,
            color: isPlaceholder ? const Color(0xFF4A5070) : AppColors.black,
            height: 1.15,
          ),
        ),
      ),
    );
  }
}

/// Formatage et ouverture dynamique des sheets selon le type de champ
/// retourné par `GET /v2/reverse-searches/journey-config`.
class ImatchDynamicFieldHelper {
  static final NumberFormat _spaceFmt = NumberFormat('#,###', 'fr_FR');

  static String formatAmountDot(int amount) {
    return _spaceFmt.format(amount).replaceAll(RegExp(r'[\s\u00A0\u202F]'), '.');
  }

  static String formatAmountSpace(int amount) {
    return _spaceFmt.format(amount).replaceAll(RegExp(r'[\u00A0\u202F]'), ' ');
  }

  static String formatDateRangeSentence(DateTime? start, DateTime? end) {
    if (start == null || end == null) return 'quelles dates ?';
    final d = DateFormat('d', 'fr_FR');
    final dm = DateFormat('d MMM', 'fr_FR');
    if (start.month == end.month && start.year == end.year) {
      return '${d.format(start)} au ${dm.format(end)}';
    }
    return '${dm.format(start)} au ${dm.format(end)}';
  }

  static String formatDateRangeChip(DateTime? start, DateTime? end) {
    if (start == null || end == null) return 'Dates';
    final dm = DateFormat('d MMM', 'fr_FR');
    return '${dm.format(start)} - ${dm.format(end)}';
  }

  static String formatGuestsSentence(int guests) {
    return '$guests personne${guests > 1 ? 's' : ''}';
  }

  static String formatGuestsChip(int guests) {
    return '$guests pers';
  }

  static String formatBudgetSentence(int? min, int? max) {
    if ((min == null || min <= 0) && (max == null || max <= 0)) {
      return 'tout budget';
    }
    if (min != null && min > 0 && max != null && max > 0) {
      final minShort = min >= 1000 && min % 1000 == 0
          ? '${min ~/ 1000}'
          : formatAmountSpace(min);
      return '$minShort et ${formatAmountSpace(max)} F';
    }
    if (max != null && max > 0) {
      return 'max ${formatAmountSpace(max)} F';
    }
    return 'dès ${formatAmountSpace(min!)} F';
  }

  static String formatBudgetChip(int? min, int? max) {
    if ((min == null || min <= 0) && (max == null || max <= 0)) {
      return 'Budget';
    }
    String shortK(int v) =>
        v >= 1000 ? '${(v / 1000).round()}k' : '$v';
    if (min != null && min > 0 && max != null && max > 0) {
      return '${shortK(min)}-${shortK(max)} F';
    }
    if (max != null && max > 0) return '≤ ${shortK(max)} F';
    return '≥ ${shortK(min!)} F';
  }

  /// Ouvre dynamiquement le sélecteur adapté au type de champ (`SELECT`, `DATE`,
  /// `INTEGER`, `AMOUNT`) et retourne les critères mis à jour.
  static Future<ImatchCriteria?> openFieldSheet({
    required BuildContext context,
    required JourneyFieldConfig field,
    required ImatchCriteria current,
  }) async {
    switch (field.type.toUpperCase()) {
      case 'LOCATION':
      case 'ADDRESS':
      case 'SELECT':
        // Pour STAY, communeId/address utilise Google Autocomplete
        if (field.options.isNotEmpty) {
          final picked = await ImatchSelectSheet.show(
            context,
            title: field.label ?? 'Sélectionner',
            options: field.options,
            selectedValue: current.cityName,
          );
          if (picked == null) return null;
          return current.copyWith(
            cityName: picked.label,
            address: picked.label,
          );
        }
        final loc = await ImatchLocationSheet.show(
          context,
          initialQuery: current.cityName,
        );
        if (loc == null) return null;
        return current.copyWith(
          communeId: loc.communeId,
          address: loc.address,
          cityName: loc.cityName,
          latitude: loc.latitude,
          longitude: loc.longitude,
        );

      case 'DATE':
      case 'DATE_RANGE':
        final range = await DateSelectionSheet.show(
          context,
          current.checkIn,
          current.checkOut,
          maxNights: 31,
        );
        if (range == null) return null;
        return current.copyWith(
          checkIn: range.start,
          checkOut: range.end,
        );

      case 'INTEGER':
      case 'GUESTS':
        final count = await ImatchIntegerSheet.show(
          context,
          title: field.label ?? 'Combien de voyageurs ?',
          initialValue: current.guests,
          min: field.min ?? 1,
          max: field.max ?? 20,
        );
        if (count == null) return null;
        return current.copyWith(guests: count);

      case 'AMOUNT':
      case 'BUDGET':
      case 'BUDGET_RANGE':
        final budget = await BudgetSelectionSheet.show(
          context,
          (current.budgetMin ?? 20000).toDouble(),
          (current.budgetMax ?? 80000).toDouble(),
        );
        if (budget == null) return null;
        return current.copyWith(
          budgetMin: budget.min.round(),
          budgetMax: budget.max.round(),
        );

      default:
        return null;
    }
  }
}
