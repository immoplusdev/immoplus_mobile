import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:immoplus/app/design_system/design_system.dart';
import 'package:immoplus/app/features/hotel/data/hotel_stay_repository.dart';
import 'package:immoplus/app/features/hotel/pages/hotel_stay_detail_page.dart';
import 'package:immoplus/app/features/hotel/widgets/hotel_stay_icon.dart';

class HotelStaysPage extends StatefulWidget {
  const HotelStaysPage({super.key});

  static const name = 'hotel_stays';
  static const routePath = '/hotel-stays';

  @override
  State<HotelStaysPage> createState() => _HotelStaysPageState();
}

class _HotelStaysPageState extends State<HotelStaysPage> {
  final _repository = HotelStayRepository();
  final List<HotelStay> _stays = [];
  String? _status;
  String? _error;
  int? _errorStatus;
  int _page = 1;
  bool _loading = false;
  bool _hasMore = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool refresh = false}) async {
    if (_loading) return;
    if (refresh) {
      _stays.clear();
      _page = 1;
      _hasMore = true;
    }
    if (!_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
      _errorStatus = null;
    });
    try {
      final result = await _repository.getStays(page: _page, status: _status);
      if (!mounted) return;
      setState(() {
        _stays.addAll(result.results);
        _page++;
        _hasMore = result.results.isNotEmpty && _stays.length < result.total;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = hotelStayErrorMessage(error);
        _errorStatus =
            error is DioException ? error.response?.statusCode : null;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _selectStatus(String? status) {
    if (_status == status) return;
    setState(() => _status = status);
    _load(refresh: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteBackground,
      appBar: AppBar(
        title: const Text('Mes séjours à l’hôtel'),
        backgroundColor: AppColors.whiteBackground,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            tooltip: 'Actualiser les séjours',
            onPressed: _loading ? null : () => _load(refresh: true),
            icon: const Icon(Iconsax.refresh),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _load(refresh: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Text('Retrouvez vos réservations',
                style: AppTypography.bodyLarge.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.immoTextPrimary,
                )),
            const SizedBox(height: 5),
            Text('Dates, suivi et services de chaque séjour, au même endroit.',
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.immoTextSecondary,
                )),
            const SizedBox(height: 20),
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: 4,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, index) => switch (index) {
                  0 => _chip('Tous', null),
                  1 => _chip('À venir', 'confirmee'),
                  2 => _chip('En cours', 'en_cours'),
                  _ => _chip('Terminés', 'terminee'),
                },
              ),
            ),
            const SizedBox(height: 20),
            if (_loading && _stays.isEmpty)
              ...List.generate(2, (_) => _loadingCard())
            else if (_error != null && _stays.isEmpty)
              _message(_error!,
                  icon: Iconsax.warning_2, retry: _errorStatus != 404)
            else if (_stays.isEmpty)
              _message('Aucun séjour pour ce filtre.',
                  icon: Iconsax.building_4, retry: false),
            for (final stay in _stays) _stayCard(stay),
            if (_error != null && _stays.isNotEmpty)
              _message(_error!,
                  icon: Iconsax.warning_2, retry: _errorStatus != 404),
            if (_hasMore && _stays.isNotEmpty)
              Center(
                child: TextButton.icon(
                  onPressed: _loading ? null : _load,
                  icon: Icon(_loading ? Iconsax.clock : Iconsax.arrow_down_1),
                  label:
                      Text(_loading ? 'Chargement…' : 'Voir plus de séjours'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, String? value) {
    final selected = _status == value;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.immoBrandPrimarySubtle : Colors.white,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: _loading ? null : () => _selectStatus(value),
          child: Container(
            height: 38,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 15),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected
                    ? AppColors.immoBrandPrimary
                    : AppColors.immoBorderDefault,
              ),
            ),
            child: Text(
              label,
              style: AppTypography.bodySmall.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: selected
                    ? AppColors.immoBrandPrimary
                    : AppColors.immoTextSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _loadingCard() => Container(
        height: 168,
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppColors.immoBgSurfaceMuted,
          borderRadius: BorderRadius.circular(20),
        ),
      );

  Widget _message(String message,
          {required IconData icon, bool retry = true}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 42),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.immoBorderDefault),
        ),
        child: Column(
          children: [
            Icon(icon, size: 32, color: AppColors.immoBrandPrimary),
            const SizedBox(height: 14),
            Text(message,
                textAlign: TextAlign.center, style: AppTypography.bodyLarge),
            if (retry) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () => _load(refresh: true),
                icon: const Icon(Iconsax.refresh),
                label: const Text('Réessayer'),
              ),
            ],
          ],
        ),
      );

  Widget _stayCard(HotelStay stay) {
    final canOpen = stay.hotelId.isNotEmpty && stay.reservationId.isNotEmpty;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.immoBorderDefault),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: !canOpen
              ? null
              : () async {
                  await context.pushNamed(
                    HotelStayDetailPage.name,
                    pathParameters: {
                      'hotelId': stay.hotelId,
                      'reservationId': stay.reservationId,
                    },
                  );
                  if (mounted) _load(refresh: true);
                },
          child: Padding(
            padding: const EdgeInsets.all(16),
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
                      borderRadius: BorderRadius.circular(12),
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
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodyLarge
                                .copyWith(fontWeight: FontWeight.w700)),
                        if (stay.reference.isNotEmpty)
                          Text('Réf. ${stay.reference}',
                              style: AppTypography.bodySmall.copyWith(
                                  color: AppColors.immoTextSecondary)),
                      ],
                    ),
                  ),
                  if (canOpen)
                    Icon(Iconsax.arrow_right_3,
                        size: 18, color: AppColors.immoTextSecondary),
                ]),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: _dateCell('Arrivée', stay.checkInDate)),
                  const SizedBox(width: 8),
                  Expanded(child: _dateCell('Départ', stay.checkOutDate)),
                ]),
                const SizedBox(height: 13),
                Row(children: [
                  _statusPill(stay.status),
                  const Spacer(),
                  if (stay.amount != null)
                    Text('${stay.amount} ${stay.currency}',
                        style: AppTypography.bodyLarge
                            .copyWith(fontWeight: FontWeight.w700)),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dateCell(String label, String? date) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.immoBgSurfaceMuted,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          Icon(Iconsax.calendar_1, size: 16, color: AppColors.immoBrandPrimary),
          const SizedBox(width: 8),
          Expanded(
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: AppTypography.bodySmall
                      .copyWith(color: AppColors.immoTextSecondary)),
              Text(hotelStayDate(date),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall
                      .copyWith(fontWeight: FontWeight.w700)),
            ],
          )),
        ]),
      );

  Widget _statusPill(String status) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.immoBrandPrimarySubtle,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(hotelStayStatusLabel(status),
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.immoBrandPrimary,
              fontWeight: FontWeight.w700,
            )),
      );
}

String hotelStayDate(String? value) {
  if (value == null || value.isEmpty) return 'Date non communiquée';
  final date = DateTime.tryParse(value);
  if (date == null) return value;
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

String hotelStayStatusLabel(String status) =>
    switch (status.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_')) {
      'en_cours' || 'departing' => 'En cours',
      'a_venir' || 'confirmee' || 'confirmed' => 'À venir',
      'en_attente_paiement' || 'pending' => 'Paiement en attente',
      'termine' || 'terminee' || 'checked_out' => 'Terminé',
      'annulee' || 'cancelled' => 'Annulé',
      'no_show' || 'noshow' => 'Non présenté à l’arrivée',
      _ =>
        status.isEmpty ? 'Statut non communiqué' : status.replaceAll('_', ' '),
    };

String hotelStayErrorMessage(Object error) {
  if (error is! DioException) {
    return 'Impossible de charger les informations du séjour.';
  }
  final status = error.response?.statusCode;
  if (status == 401) {
    return 'Votre session a expiré. Reconnectez-vous pour consulter vos séjours.';
  }
  if (status == 404) {
    return 'Ce service hôtelier n’est pas disponible sur le serveur actuellement (404).';
  }
  if (status == 403) {
    return 'Vous n’avez pas accès à ce séjour.';
  }
  if (error.type == DioExceptionType.connectionError ||
      error.type == DioExceptionType.connectionTimeout ||
      error.type == DioExceptionType.receiveTimeout ||
      error.type == DioExceptionType.sendTimeout) {
    return 'Connexion indisponible. Vérifiez votre réseau puis réessayez.';
  }
  if (status == 400 || status == 422) {
    final data = error.response?.data;
    if (data is Map && data['message'] is String) {
      final message = (data['message'] as String).trim();
      if (message.isNotEmpty && message.length <= 180) return message;
    }
    return 'Vérifiez les informations saisies puis réessayez.';
  }
  if (status != null && status >= 500) {
    return 'Le serveur hôtelier ne répond pas pour le moment ($status).';
  }
  if (status != null) {
    return 'La demande n’a pas abouti (erreur $status). Réessayez plus tard.';
  }
  return 'Impossible de joindre le serveur hôtelier. Vérifiez votre connexion.';
}
