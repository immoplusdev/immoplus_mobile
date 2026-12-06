import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:immoplus/app/design_system/design_system.dart';
import 'package:immoplus/app/features/hotel/data/hotel_stay_repository.dart';
import 'package:url_launcher/url_launcher.dart';

import 'hotel_stays_page.dart';

enum HotelStayAction {
  breakfast('breakfast', 'Petits déjeuners', Iconsax.coffee),
  change('change', 'Modifier le séjour', Iconsax.calendar_edit),
  changes('changes', 'Suivi des modifications', Iconsax.clock),
  requests('requests', 'Demandes pendant le séjour', Iconsax.message_question),
  newRequest('new-request', 'Nouvelle demande', Iconsax.add_circle),
  invoice('invoice', 'Facture', Iconsax.receipt_1),
  review('review', 'Avis sur l’hôtel', Iconsax.star),
  cancel('cancel', 'Annuler le séjour', Iconsax.close_circle);

  const HotelStayAction(this.slug, this.title, this.icon);

  final String slug;
  final String title;
  final IconData icon;

  String get routeName => 'hotel_stay_${slug.replaceAll('-', '_')}';
}

class HotelStayActionPage extends StatefulWidget {
  const HotelStayActionPage({
    super.key,
    required this.hotelId,
    required this.reservationId,
    required this.action,
    this.asSheet = false,
    this.canRequestService = false,
  });

  final String hotelId;
  final String reservationId;
  final HotelStayAction action;
  final bool asSheet;
  final bool canRequestService;

  @override
  State<HotelStayActionPage> createState() => _HotelStayActionPageState();
}

class _HotelStayActionPageState extends State<HotelStayActionPage> {
  final _repository = HotelStayRepository();
  String _requestType = 'room_service';
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _comment = TextEditingController();
  final _special = TextEditingController();
  final _reason = TextEditingController();

  Object? _data;
  String? _error;
  int? _errorStatus;
  String? _formError;
  bool _loading = true;
  bool _busy = false;
  bool _opening = false;
  bool _closing = false;
  int _rating = 5;
  bool _breakfast = false;
  DateTime? _checkIn;
  DateTime? _checkOut;
  bool? _datePickerForArrival;

  @override
  void initState() {
    super.initState();
    if (widget.action == HotelStayAction.newRequest) {
      _loading = false;
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _comment.dispose();
    _special.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _errorStatus = null;
    });
    try {
      final Future<Object?> result = switch (widget.action) {
        HotelStayAction.breakfast =>
          _repository.getBreakfast(widget.hotelId, widget.reservationId),
        HotelStayAction.change =>
          _repository.getStay(widget.hotelId, widget.reservationId),
        HotelStayAction.changes =>
          _repository.getChangeRequests(widget.hotelId, widget.reservationId),
        HotelStayAction.requests =>
          _repository.getRequests(widget.hotelId, widget.reservationId),
        HotelStayAction.invoice =>
          _repository.getInvoice(widget.hotelId, widget.reservationId),
        HotelStayAction.review =>
          _repository.getReview(widget.hotelId, widget.reservationId),
        HotelStayAction.cancel => _repository.getCancellationQuote(
            widget.hotelId, widget.reservationId),
        HotelStayAction.newRequest => Future<Object?>.value(null),
      };
      final data = await result;
      if (!mounted) return;
      setState(() {
        _data = data;
        if (data is HotelStay) {
          _checkIn = DateTime.tryParse(data.checkInDate ?? '');
          _checkOut = DateTime.tryParse(data.checkOutDate ?? '');
          _breakfast = data.withBreakfast ?? false;
        }
      });
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = hotelStayErrorMessage(error);
        _errorStatus = error.response?.statusCode;
        if (_errorStatus == 404 && widget.action == HotelStayAction.invoice) {
          _error = null;
          _data = <String, dynamic>{};
        }
      });
    } catch (error) {
      if (mounted) setState(() => _error = hotelStayErrorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit(Future<void> Function() action, String success) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _formError = null;
    });
    var completed = false;
    try {
      await action();
      completed = true;
    } catch (error) {
      if (mounted) setState(() => _formError = hotelStayErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!completed || !mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(success)));
    _back(updated: true);
  }

  void _back({bool updated = false}) {
    if (widget.asSheet) {
      if (_closing) return;
      _closing = true;
      FocusManager.instance.primaryFocus?.unfocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop(updated);
      });
      return;
    }
    if (context.canPop()) {
      context.pop(updated);
    } else {
      context.goNamed('hotel_stay_detail', pathParameters: {
        'hotelId': widget.hotelId,
        'reservationId': widget.reservationId,
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.asSheet) {
      return SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.immoBorderDefault,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 12, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(widget.action.title,
                        style: AppTypography.bodyMedium
                            .copyWith(fontWeight: FontWeight.w600)),
                  ),
                  if (widget.action != HotelStayAction.newRequest && !_loading)
                    IconButton(
                      tooltip: 'Actualiser',
                      icon: const Icon(Iconsax.refresh),
                      onPressed: _busy ? null : _load,
                    ),
                  IconButton(
                    tooltip: 'Fermer',
                    icon: const Icon(Iconsax.close_circle),
                    onPressed: _back,
                  ),
                ],
              ),
            ),
            Expanded(child: _body()),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: AppColors.whiteBackground,
      appBar: AppBar(
        backgroundColor: AppColors.whiteBackground,
        surfaceTintColor: Colors.transparent,
        title: Text(widget.action.title,
            style:
                AppTypography.bodyMedium.copyWith(fontWeight: FontWeight.w500)),
        leading: IconButton(
          tooltip: 'Retour',
          icon: const Icon(Iconsax.arrow_left_2),
          onPressed: _back,
        ),
        actions: [
          if (widget.action != HotelStayAction.newRequest && !_loading)
            IconButton(
              tooltip: 'Actualiser',
              icon: const Icon(Iconsax.refresh),
              onPressed: _busy ? null : _load,
            ),
        ],
      ),
      body: _body(),
    );
  }

  Widget _body() => _loading
      ? const Center(child: CircularProgressIndicator())
      : _error != null
          ? _errorView()
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
                children: [
                  _header(),
                  const SizedBox(height: 28),
                  ..._content(),
                ],
              ),
            );

  Widget _header() => Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
      decoration: BoxDecoration(
        color: AppColors.immoBrandPrimarySubtle,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Icon(widget.action.icon, color: AppColors.immoBrandPrimary),
          ),
          const SizedBox(height: 18),
          Text(widget.action.title,
              style: AppTypography.h3.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 7),
          Text(_subtitle(),
              style: AppTypography.bodyMedium
                  .copyWith(color: AppColors.immoTextSecondary)),
        ],
      ));

  String _subtitle() => switch (widget.action) {
        HotelStayAction.breakfast => 'Prestations prévues et servies par jour.',
        HotelStayAction.change => 'Modifiez les dates ou vos préférences.',
        HotelStayAction.changes => 'Retrouvez vos demandes de modification.',
        HotelStayAction.requests => 'Suivez les demandes envoyées à l’hôtel.',
        HotelStayAction.newRequest => 'Décrivez le service souhaité.',
        HotelStayAction.invoice => 'Consultez le document disponible.',
        HotelStayAction.review => 'Retrouvez ou déposez votre avis.',
        HotelStayAction.cancel =>
          'Consultez les conditions avant de confirmer.',
      };

  List<Widget> _content() => switch (widget.action) {
        HotelStayAction.breakfast => _breakfastContent(),
        HotelStayAction.change => _changeContent(),
        HotelStayAction.changes =>
          _requestContent(_data, empty: 'Aucune modification demandée.'),
        HotelStayAction.requests => _requestContent(_data,
            empty: 'Aucune demande enregistrée.',
            allowNew: widget.canRequestService && !widget.asSheet),
        HotelStayAction.newRequest => _newRequestContent(),
        HotelStayAction.invoice => _invoiceContent(),
        HotelStayAction.review => _reviewContent(),
        HotelStayAction.cancel => _cancelContent(),
      };

  Widget _errorView() => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Iconsax.warning_2,
                  size: 36, color: AppColors.immoBrandPrimary),
              const SizedBox(height: 16),
              Text(_error!,
                  textAlign: TextAlign.center, style: AppTypography.bodyLarge),
              const SizedBox(height: 20),
              if (_errorStatus != 404 &&
                  _errorStatus != 403 &&
                  _errorStatus != 401)
                OutlinedButton.icon(
                  onPressed: _load,
                  icon: const Icon(Iconsax.refresh),
                  label: const Text('Réessayer'),
                ),
              TextButton.icon(
                onPressed: _back,
                icon: const Icon(Iconsax.arrow_left_2),
                label: const Text('Retour au séjour'),
              ),
            ],
          ),
        ),
      );

  Widget _card(Widget child) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.white,
          border: Border.all(color: AppColors.immoBorderDefault),
          borderRadius: BorderRadius.circular(24),
        ),
        child: child,
      );

  Widget _empty(String message) => _card(Text(message,
      style: AppTypography.bodyLarge
          .copyWith(color: AppColors.immoTextSecondary)));

  Widget _fieldError() => _formError == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(_formError!,
              style: AppTypography.bodySmall
                  .copyWith(color: AppColors.immoFeedbackError)),
        );

  Widget _primaryButton(String label, IconData icon, VoidCallback onPressed) =>
      SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              shape: const StadiumBorder(),
              textStyle: AppTypography.bodyMedium
                  .copyWith(fontWeight: FontWeight.w500),
            ),
            onPressed: _busy ? null : onPressed,
            icon: Icon(icon, size: 20),
            label: Text(_busy ? 'Envoi en cours…' : label),
          ),
        ),
      );

  List<Widget> _breakfastContent() {
    final days = _data is List
        ? (_data as List).whereType<Map<String, dynamic>>().toList()
        : <Map<String, dynamic>>[];
    if (days.isEmpty) return [_empty('Aucun petit déjeuner enregistré.')];
    return [
      for (final day in days) ...[
        _card(Row(children: [
          Icon(Iconsax.coffee, color: AppColors.immoBrandPrimary),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(hotelStayDate(day['date']?.toString()),
                  style: AppTypography.bodyLarge
                      .copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(
                  day['servi'] == true
                      ? 'Servi'
                      : day['prevu'] == true
                          ? 'Prévu'
                          : 'Non prévu',
                  style: AppTypography.bodySmall
                      .copyWith(color: AppColors.immoTextSecondary)),
            ],
          )),
          Text('${day['montant'] ?? 0} XOF', style: AppTypography.bodySmall),
        ])),
        const SizedBox(height: 10),
      ],
    ];
  }

  List<Widget> _requestContent(Object? data,
      {required String empty, bool allowNew = false}) {
    final requests = data is List
        ? data.whereType<Map<String, dynamic>>().toList()
        : <Map<String, dynamic>>[];
    return [
      if (allowNew) ...[
        _primaryButton('Nouvelle demande', Iconsax.add_circle, () async {
          if (_opening) return;
          _opening = true;
          try {
            final created = await context.pushNamed<bool>(
              HotelStayAction.newRequest.routeName,
              pathParameters: {
                'hotelId': widget.hotelId,
                'reservationId': widget.reservationId,
              },
            );
            if (created == true && mounted) await _load();
          } catch (error) {
            if (mounted) {
              setState(() => _formError = hotelStayErrorMessage(error));
            }
          } finally {
            _opening = false;
          }
        }),
        const SizedBox(height: 20),
        _fieldError(),
      ],
      if (requests.isEmpty) _empty(empty),
      for (final request in requests) ...[
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${request['title'] ?? request['type'] ?? 'Demande'}',
              style: AppTypography.bodyLarge
                  .copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text('${request['statut'] ?? request['status'] ?? 'En attente'}',
              style: AppTypography.bodySmall
                  .copyWith(color: AppColors.immoBrandPrimary)),
          if ('${request['description'] ?? ''}'.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('${request['description']}', style: AppTypography.bodySmall),
          ],
        ])),
        const SizedBox(height: 10),
      ],
    ];
  }

  List<Widget> _newRequestContent() => [
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          DropdownButtonFormField<String>(
            initialValue: _requestType,
            decoration: const InputDecoration(
                labelText: 'Type de service',
                prefixIcon: Icon(Iconsax.category)),
            items: const [
              DropdownMenuItem(
                  value: 'room_service', child: Text('Service en chambre')),
              DropdownMenuItem(value: 'concierge', child: Text('Conciergerie')),
              DropdownMenuItem(value: 'laundry', child: Text('Blanchisserie')),
              DropdownMenuItem(value: 'spa', child: Text('Spa')),
              DropdownMenuItem(value: 'cleaning', child: Text('Ménage')),
              DropdownMenuItem(value: 'transfer', child: Text('Transfert')),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _requestType = value);
            },
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                labelText: 'Objet', prefixIcon: Icon(Iconsax.message_question)),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _description,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                labelText: 'Description',
                alignLabelWithHint: true,
                prefixIcon: Icon(Iconsax.note_2)),
          ),
        ])),
        const SizedBox(height: 20),
        _fieldError(),
        _primaryButton('Envoyer la demande', Iconsax.send_1, () {
          if (_title.text.trim().isEmpty) {
            setState(() => _formError = 'Indiquez l’objet de la demande.');
            return;
          }
          _submit(
              () => _repository
                      .createRequest(widget.hotelId, widget.reservationId, {
                    'type': _requestType,
                    'title': _title.text.trim(),
                    'description': _description.text.trim(),
                  }),
              'Demande envoyée.');
        }),
      ];

  Map<String, dynamic> get _mapData {
    final data = _data;
    if (data is Map<String, dynamic>) return data;
    return <String, dynamic>{};
  }

  List<Widget> _invoiceContent() {
    final raw = _mapData;
    final payload = raw['facture'] is Map
        ? Map<String, dynamic>.from(raw['facture'] as Map)
        : raw;
    final url =
        (payload['downloadUrl'] ?? payload['download_url'] ?? payload['url'])
            ?.toString();
    final status =
        '${payload['status'] ?? payload['statut'] ?? ''}'.toLowerCase();
    return [
      _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
            url != null && url.isNotEmpty
                ? 'Facture disponible'
                : status == 'pending' || status == 'en_attente'
                    ? 'Facture en préparation'
                    : 'Aucune facture disponible',
            style:
                AppTypography.bodyLarge.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Text(
            url != null && url.isNotEmpty
                ? 'Vous pouvez ouvrir la facture de ce séjour.'
                : status == 'pending' || status == 'en_attente'
                    ? 'L’hôtel prépare votre facture. Revenez consulter cette page plus tard.'
                    : 'Aucune facture téléchargeable n’est disponible pour ce séjour actuellement.',
            style: AppTypography.bodySmall
                .copyWith(color: AppColors.immoTextSecondary)),
      ])),
      if (url != null && url.isNotEmpty) ...[
        const SizedBox(height: 20),
        _primaryButton('Ouvrir la facture', Iconsax.document_download,
            () async {
          final uri = Uri.tryParse(url);
          if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
            setState(() => _formError =
                'Le lien de facture reçu est invalide. Contactez l’hôtel.');
            return;
          }
          try {
            final opened =
                await launchUrl(uri, mode: LaunchMode.externalApplication);
            if (!opened && mounted) {
              setState(() => _formError =
                  'Le document n’a pas pu être ouvert. Réessayez.');
            }
          } catch (error) {
            if (mounted) {
              setState(() => _formError = hotelStayErrorMessage(error));
            }
          }
        }),
        const SizedBox(height: 12),
        _fieldError(),
      ],
    ];
  }

  List<Widget> _reviewContent() {
    final review = _mapData;
    if (review['globalRating'] != null || review['rating'] != null) {
      return [
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${review['globalRating'] ?? review['rating']} / 5',
              style: AppTypography.bodyLarge.copyWith(
                  color: AppColors.immoBrandPrimary,
                  fontWeight: FontWeight.w700)),
          if ('${review['body'] ?? review['comment'] ?? ''}'
              .trim()
              .isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('${review['body'] ?? review['comment']}',
                style: AppTypography.bodyLarge),
          ],
          if ('${review['response'] ?? ''}'.trim().isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('Réponse de l’hôtel',
                style: AppTypography.bodySmall
                    .copyWith(color: AppColors.immoTextSecondary)),
            const SizedBox(height: 6),
            Text('${review['response']}', style: AppTypography.bodyLarge),
          ],
        ])),
      ];
    }
    return [
      _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Votre note', style: AppTypography.bodyLarge),
        const SizedBox(height: 10),
        Wrap(spacing: 14, runSpacing: 8, children: [
          for (var n = 1; n <= 5; n++)
            IconButton(
              tooltip: '$n étoile${n > 1 ? 's' : ''}',
              onPressed: () => setState(() => _rating = n),
              icon: Icon(n <= _rating ? Iconsax.star1 : Iconsax.star,
                  color: AppColors.immoBrandPrimary, size: 28),
            ),
        ]),
        const SizedBox(height: 24),
        TextField(
          controller: _comment,
          maxLines: 4,
          decoration: const InputDecoration(
              labelText: 'Votre commentaire',
              alignLabelWithHint: true,
              prefixIcon: Icon(Iconsax.edit_2)),
        ),
      ])),
      const SizedBox(height: 20),
      _fieldError(),
      _primaryButton('Envoyer mon avis', Iconsax.send_1, () {
        if (_comment.text.trim().isEmpty) {
          setState(() => _formError = 'Ajoutez un commentaire avant l’envoi.');
          return;
        }
        _submit(
            () => _repository.createReview(widget.hotelId, widget.reservationId,
                _rating, _comment.text.trim()),
            'Votre avis a été envoyé.');
      }),
    ];
  }

  void _pickDate({required bool arrival}) {
    setState(() => _datePickerForArrival = arrival);
  }

  Widget _inlineDatePicker() {
    final today = DateUtils.dateOnly(DateTime.now());
    final arrival = _datePickerForArrival!;
    final initial = arrival ? _checkIn : _checkOut;
    final earliest = arrival ? today : (_checkIn ?? today);
    final last = today.add(const Duration(days: 730));
    final safeEarliest = earliest.isAfter(last) ? last : earliest;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(arrival ? 'Choisir l’arrivée' : 'Choisir le départ',
            style:
                AppTypography.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
        SizedBox(
          height: 340,
          child: CalendarDatePicker(
            initialDate: initial != null &&
                    !initial.isBefore(safeEarliest) &&
                    !initial.isAfter(last)
                ? initial
                : safeEarliest,
            firstDate: safeEarliest,
            lastDate: last,
            onDateChanged: (selected) {
              setState(() {
                if (arrival) {
                  _checkIn = selected;
                  if (_checkOut != null && !_checkOut!.isAfter(selected)) {
                    _checkOut = null;
                  }
                } else {
                  _checkOut = selected;
                }
                _datePickerForArrival = null;
              });
            },
          ),
        ),
      ],
    );
  }

  List<Widget> _changeContent() => [
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Iconsax.calendar_1),
            title: const Text('Arrivée'),
            subtitle: Text(hotelStayDate(_checkIn?.toIso8601String())),
            onTap: () => _pickDate(arrival: true),
          ),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Iconsax.calendar_1),
            title: const Text('Départ'),
            subtitle: Text(hotelStayDate(_checkOut?.toIso8601String())),
            onTap: () => _pickDate(arrival: false),
          ),
          if (_datePickerForArrival != null) ...[
            const Divider(),
            _inlineDatePicker(),
          ],
          const Divider(),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Iconsax.coffee),
            title: const Text('Petit déjeuner'),
            value: _breakfast,
            onChanged: (value) => setState(() => _breakfast = value),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _special,
            maxLines: 3,
            decoration: const InputDecoration(
                labelText: 'Demandes spéciales',
                prefixIcon: Icon(Iconsax.message_question)),
          ),
        ])),
        const SizedBox(height: 20),
        _fieldError(),
        _primaryButton('Envoyer la modification', Iconsax.send_1, () {
          if (_checkIn == null ||
              _checkOut == null ||
              !_checkOut!.isAfter(_checkIn!)) {
            setState(
                () => _formError = 'Choisissez des dates de séjour valides.');
            return;
          }
          _submit(() async {
            await _repository
                .requestChange(widget.hotelId, widget.reservationId, {
              'checkInDate': _apiDate(_checkIn!),
              'checkOutDate': _apiDate(_checkOut!),
              'avecPetitDejeuner': _breakfast,
              'demandesSpeciales': _special.text.trim(),
            });
          }, 'Demande envoyée à l’hôtel pour validation.');
        }),
      ];

  List<Widget> _cancelContent() {
    final quote = _mapData;
    return [
      _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Remboursement estimé',
            style: AppTypography.bodySmall
                .copyWith(color: AppColors.immoTextSecondary)),
        const SizedBox(height: 6),
        Text(
            '${quote['estimatedRefundAmount'] ?? quote['refundAmount'] ?? 'À confirmer'} ${quote['currency'] ?? 'XOF'}',
            style:
                AppTypography.bodyLarge.copyWith(fontWeight: FontWeight.w700)),
        if ('${quote['policy'] ?? ''}'.trim().isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('${quote['policy']}', style: AppTypography.bodySmall),
        ],
      ])),
      const SizedBox(height: 18),
      _card(TextField(
        controller: _reason,
        maxLines: 3,
        decoration: const InputDecoration(
            labelText: 'Motif de l’annulation',
            prefixIcon: Icon(Iconsax.note_2)),
      )),
      const SizedBox(height: 20),
      _fieldError(),
      _primaryButton('Confirmer l’annulation', Iconsax.close_circle, () {
        if (_reason.text.trim().isEmpty) {
          setState(() => _formError = 'Indiquez un motif d’annulation.');
          return;
        }
        _submit(
            () => _repository.cancel(
                widget.hotelId, widget.reservationId, _reason.text.trim()),
            'Demande d’annulation envoyée.');
      }),
    ];
  }
}

String _apiDate(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
