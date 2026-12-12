import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:immoplus/app/design_system/design_system.dart';
import 'package:immoplus/app/features/hotel/data/hotel_stay_repository.dart';
import 'package:immoplus/app/features/hotel/widgets/hotel_stay_icon.dart';
import 'package:immoplus/app/features/hotel/pages/hotel_stay_action_page.dart';

import 'hotel_stays_page.dart';

class HotelStayDetailPage extends StatefulWidget {
  const HotelStayDetailPage({
    super.key,
    required this.hotelId,
    required this.reservationId,
  });

  static const name = 'hotel_stay_detail';
  static const routePath = '/hotel-stays/:hotelId/:reservationId';
  static String route(String hotelId, String reservationId) =>
      '/hotel-stays/${Uri.encodeComponent(hotelId)}/${Uri.encodeComponent(reservationId)}';

  final String hotelId;
  final String reservationId;

  @override
  State<HotelStayDetailPage> createState() => _HotelStayDetailPageState();
}

class _HotelStayDetailPageState extends State<HotelStayDetailPage> {
  final _repository = HotelStayRepository();
  HotelStay? _stay;
  String? _error;
  int? _errorStatus;
  bool _loading = true;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _errorStatus = null;
    });
    try {
      final stay =
          await _repository.getStay(widget.hotelId, widget.reservationId);
      if (mounted) setState(() => _stay = stay);
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorStatus =
              error is DioException ? error.response?.statusCode : null;
          _error = _errorStatus == 404
              ? 'Séjour introuvable ou service indisponible sur ce serveur (404).'
              : hotelStayErrorMessage(error);
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(HotelStayAction action) async {
    if (_opening) return;
    _opening = true;
    try {
      final updated = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        enableDrag: false,
        isDismissible: false,
        backgroundColor: AppColors.whiteBackground,
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        builder: (sheetContext) => Padding(
          padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(sheetContext).bottom),
          child: FractionallySizedBox(
            heightFactor: 0.88,
            child: HotelStayActionPage(
              hotelId: widget.hotelId,
              reservationId: widget.reservationId,
              action: action,
              asSheet: true,
              canRequestService: _stay?.canRequestService ?? false,
            ),
          ),
        ),
      );
      if (updated == true) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
        if (mounted) await _load();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(hotelStayErrorMessage(error))),
        );
      }
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteBackground,
      appBar: AppBar(
        title: const Text('Détail du séjour'),
        backgroundColor: AppColors.whiteBackground,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Retour',
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.goNamed(HotelStaysPage.name);
            }
          },
          icon: const Icon(Iconsax.arrow_left_2),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!),
                      if (_errorStatus != 404)
                        TextButton.icon(
                            onPressed: _load,
                            icon: const Icon(Iconsax.refresh),
                            label: const Text('Réessayer')),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                  children: [
                    _summary(),
                    if (_stay!.isCompleted) ...[
                      const SizedBox(height: 14),
                      _statusNotice(
                          'Séjour terminé : vous pouvez consulter la facture et déposer un avis. Les demandes et modifications sont closes.'),
                    ] else if (!_stay!.canChangeOrCancel &&
                        !_stay!.canRequestService) ...[
                      const SizedBox(height: 14),
                      _statusNotice(
                          'Ce séjour n’est plus actif. Les nouvelles demandes ne sont plus disponibles.'),
                    ],
                    const SizedBox(height: 24),
                    _sectionTitle('Organiser mon séjour'),
                    _action(
                        Iconsax.coffee,
                        'Petits déjeuners',
                        'Prévus, servis et facturés par jour',
                        () => _open(HotelStayAction.breakfast)),
                    if (_stay!.canChangeOrCancel)
                      _action(
                          Iconsax.calendar_edit,
                          'Demander une modification',
                          'Dates, petit déjeuner, besoins particuliers',
                          () => _open(HotelStayAction.change)),
                    _action(
                        Iconsax.clock,
                        'Suivre mes modifications',
                        'Demandes et validation de l’hôtel',
                        () => _open(HotelStayAction.changes)),
                    _action(
                        Iconsax.message_question,
                        'Demandes pendant le séjour',
                        'Suivre vos demandes',
                        () => _open(HotelStayAction.requests)),
                    if (_stay!.canRequestService)
                      _action(
                          Iconsax.add_circle,
                          'Demander un service',
                          'Contacter l’hôtel pendant le séjour',
                          () => _open(HotelStayAction.newRequest)),
                    if (_stay!.isCompleted) ...[
                      const SizedBox(height: 16),
                      _sectionTitle('Documents et avis'),
                      _action(
                          Iconsax.receipt_1,
                          'Facture',
                          'Voir et télécharger la facture',
                          () => _open(HotelStayAction.invoice)),
                      _action(
                          Iconsax.star,
                          'Avis sur l’hôtel',
                          'Consulter ou déposer votre avis',
                          () => _open(HotelStayAction.review)),
                    ],
                    if (_stay!.canChangeOrCancel) ...[
                      const SizedBox(height: 16),
                      _sectionTitle('Annulation'),
                      _action(
                          Iconsax.close_circle,
                          'Demander une annulation',
                          'Voir le remboursement estimé avant de confirmer',
                          () => _open(HotelStayAction.cancel)),
                    ],
                  ],
                ),
    );
  }

  Widget _summary() {
    final stay = _stay!;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.immoBorderDefault),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.immoBrandPrimarySubtle,
                borderRadius: BorderRadius.circular(999),
              ),
              child: HotelStayIcon(
                color: AppColors.immoBrandPrimary,
                backgroundColor: AppColors.immoBrandPrimarySubtle,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(stay.hotelName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyLarge
                        .copyWith(fontWeight: FontWeight.w600)),
                if (stay.reference.isNotEmpty)
                  Text('Réf. ${stay.reference}',
                      style: AppTypography.bodySmall
                          .copyWith(color: AppColors.immoTextSecondary)),
              ],
            )),
          ]),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: _dateTile('Arrivée prévue', stay.checkInDate)),
            const SizedBox(width: 8),
            Expanded(child: _dateTile('Départ prévu', stay.checkOutDate)),
          ]),
          const SizedBox(height: 16),
          _line('Statut du séjour', hotelStayStatusLabel(stay.status)),
          _line('Check-in',
              hotelStayStatusLabel(stay.checkinStatus ?? 'indisponible')),
          if (stay.actualCheckinDate != null)
            _line('Arrivée réelle', hotelStayDate(stay.actualCheckinDate)),
          _line('Check-out',
              hotelStayStatusLabel(stay.checkoutStatus ?? 'indisponible')),
          if (stay.actualCheckoutDate != null)
            _line('Départ réel', hotelStayDate(stay.actualCheckoutDate)),
          if (stay.amount != null)
            _line('Montant total', '${stay.amount} ${stay.currency}'),
          if (stay.deposit != null)
            _line('Acompte payé', '${stay.deposit} ${stay.currency}'),
        ],
      ),
    );
  }

  Widget _statusNotice(String message) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.immoBrandPrimarySubtle,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Iconsax.info_circle,
                size: 20, color: AppColors.immoBrandPrimary),
            const SizedBox(width: 12),
            Expanded(child: Text(message, style: AppTypography.bodySmall)),
          ],
        ),
      );

  Widget _dateTile(String label, String? date) => Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: AppColors.immoBgSurfaceMuted,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Iconsax.calendar_1, size: 17, color: AppColors.immoBrandPrimary),
          const SizedBox(height: 9),
          Text(label,
              style: AppTypography.bodySmall
                  .copyWith(color: AppColors.immoTextSecondary)),
          const SizedBox(height: 2),
          Text(hotelStayDate(date),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySmall
                  .copyWith(fontWeight: FontWeight.w500)),
        ]),
      );

  Widget _sectionTitle(String title) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(title,
            style:
                AppTypography.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
      );

  Widget _line(String label, String value) => Padding(
        padding: const EdgeInsets.only(top: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
                child: Text(label,
                    style: TextStyle(color: AppColors.immoTextSecondary))),
            Expanded(child: Text(value, textAlign: TextAlign.end)),
          ],
        ),
      );

  Widget _action(
          IconData icon, String title, String subtitle, VoidCallback onTap) =>
      Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppColors.immoBorderDefault),
          borderRadius: BorderRadius.circular(22),
        ),
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.immoBrandPrimarySubtle,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Icon(icon, color: AppColors.immoBrandPrimary, size: 20),
          ),
          title: Text(title,
              style: AppTypography.bodyMedium
                  .copyWith(fontWeight: FontWeight.w500)),
          subtitle: Text(subtitle,
              style: AppTypography.bodySmall
                  .copyWith(color: AppColors.immoTextSecondary)),
          trailing: Icon(Iconsax.arrow_right_3,
              size: 17, color: AppColors.immoTextSecondary),
          onTap: onTap,
        ),
      );
}
