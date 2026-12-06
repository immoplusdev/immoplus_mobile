import 'package:dio/dio.dart';
import 'package:immoplus/app/core/config/injection.dart';

/// Client endpoints for the authenticated traveler's hotel stays.
class HotelStayRepository {
  HotelStayRepository({Dio? dio}) : _dio = dio ?? getIt<Dio>();

  final Dio _dio;

  Future<HotelStayPage> getStays({int page = 1, String? status}) async {
    final response = await _dio.get<Object?>(
      '/pms/hotels/reservations',
      queryParameters: {
        'page': page,
        'limit': 10,
        if (status != null) 'statut': status,
      },
    );
    final json = _map(response.data);
    return HotelStayPage(
      page: _integer(json['page']) ?? page,
      total: _integer(json['total']) ?? 0,
      results: _items(json['resultats']).map(HotelStay.fromJson).toList(),
    );
  }

  Future<HotelStay> getStay(String hotelId, String reservationId) async {
    final response = await _dio.get<Object?>(_stayPath(hotelId, reservationId));
    return HotelStay.fromJson(_map(response.data));
  }

  Future<List<Map<String, dynamic>>> getBreakfast(
      String hotelId, String reservationId) async {
    final response = await _dio
        .get<Object?>('${_stayPath(hotelId, reservationId)}/breakfast');
    return _items(_map(response.data)['jours']);
  }

  Future<List<Map<String, dynamic>>> getChangeRequests(
      String hotelId, String reservationId) async {
    final response = await _dio
        .get<Object?>('${_stayPath(hotelId, reservationId)}/change-requests');
    return _collection(response.data);
  }

  Future<Map<String, dynamic>> requestChange(String hotelId,
      String reservationId, Map<String, dynamic> request) async {
    final response = await _dio.post<Object?>(
        '${_stayPath(hotelId, reservationId)}/change-requests',
        data: request);
    return _map(response.data);
  }

  Future<Map<String, dynamic>> getCancellationQuote(
      String hotelId, String reservationId) async {
    final response = await _dio.get<Object?>(
        '${_stayPath(hotelId, reservationId)}/cancellation-quote');
    return _map(response.data);
  }

  Future<void> cancel(
      String hotelId, String reservationId, String reason) async {
    await _dio.post<Object?>(
      '${_stayPath(hotelId, reservationId)}/cancellation',
      data: {'reason': reason},
    );
  }

  Future<List<Map<String, dynamic>>> getRequests(
      String hotelId, String reservationId) async {
    final response = await _dio
        .get<Object?>('${_stayPath(hotelId, reservationId)}/requests');
    return _collection(response.data);
  }

  Future<void> createRequest(String hotelId, String reservationId,
      Map<String, dynamic> request) async {
    await _dio.post<Object?>('${_stayPath(hotelId, reservationId)}/requests',
        data: request);
  }

  Future<Map<String, dynamic>> getInvoice(
      String hotelId, String reservationId) async {
    final response =
        await _dio.get<Object?>('${_stayPath(hotelId, reservationId)}/invoice');
    return _map(response.data);
  }

  Future<Map<String, dynamic>> getReview(
      String hotelId, String reservationId) async {
    final response =
        await _dio.get<Object?>('${_stayPath(hotelId, reservationId)}/review');
    return _map(response.data);
  }

  Future<void> createReview(
      String hotelId, String reservationId, int rating, String comment) async {
    await _dio.post<Object?>(
      '${_stayPath(hotelId, reservationId)}/review',
      data: {'rating': rating, 'comment': comment},
    );
  }

  String _stayPath(String hotelId, String reservationId) =>
      '/pms/hotels/${Uri.encodeComponent(hotelId)}/reservations/${Uri.encodeComponent(reservationId)}';
}

class HotelStayPage {
  const HotelStayPage({
    required this.page,
    required this.total,
    required this.results,
  });

  final int page;
  final int total;
  final List<HotelStay> results;
}

class HotelStay {
  const HotelStay({
    required this.reservationId,
    required this.hotelId,
    required this.hotelName,
    required this.reference,
    required this.status,
    this.checkInDate,
    this.checkOutDate,
    this.amount,
    this.deposit,
    this.currency = 'XOF',
    this.checkinStatus,
    this.checkoutStatus,
    this.actualCheckinDate,
    this.actualCheckoutDate,
    this.withBreakfast,
  });

  final String reservationId;
  final String hotelId;
  final String hotelName;
  final String reference;
  final String status;
  final String? checkInDate;
  final String? checkOutDate;
  final num? amount;
  final num? deposit;
  final String currency;
  final String? checkinStatus;
  final String? checkoutStatus;
  final String? actualCheckinDate;
  final String? actualCheckoutDate;
  final bool? withBreakfast;

  bool get canChangeOrCancel => {
        'en_attente_paiement',
        'confirmee',
        'pending',
        'confirmed'
      }.contains(status.toLowerCase());

  bool get canRequestService => {
        'confirmee',
        'en_cours',
        'confirmed',
        'checked_in',
        'departing'
      }.contains(status.toLowerCase());

  bool get isCompleted =>
      {'terminee', 'termine', 'completed'}.contains(status.toLowerCase());

  factory HotelStay.fromJson(Map<String, dynamic> json) {
    final hotel = _map(json['hotel']);
    final sejour = _map(json['sejour']);
    final tarification = _map(json['tarification']);
    final paiement = _map(json['paiement']);
    final petitDejeuner = _map(tarification['petitDejeuner']);
    final checkin = _map(json['checkin']);
    final checkout = _map(json['checkout']);
    return HotelStay(
      reservationId: '${json['reservationId'] ?? json['id'] ?? ''}',
      hotelId: '${hotel['hotelId'] ?? json['hotelId'] ?? ''}',
      hotelName: '${hotel['nom'] ?? json['hotelNom'] ?? 'Hôtel'}',
      reference: '${json['reference'] ?? ''}',
      status: '${json['statut'] ?? ''}',
      checkInDate: (json['checkInDate'] ?? sejour['checkInDate'])?.toString(),
      checkOutDate:
          (json['checkOutDate'] ?? sejour['checkOutDate'])?.toString(),
      amount: _number(json['montantTotal'] ?? tarification['montantTotal']),
      deposit: _number(json['acomptePaye'] ?? paiement['acomptePaye']),
      currency: '${json['devise'] ?? tarification['devise'] ?? 'XOF'}',
      checkinStatus: checkin['statut']?.toString(),
      checkoutStatus: checkout['statut']?.toString(),
      actualCheckinDate: checkin['checkinDate']?.toString(),
      actualCheckoutDate: checkout['checkoutDate']?.toString(),
      withBreakfast: json['avecPetitDejeuner'] is bool
          ? json['avecPetitDejeuner'] as bool
          : petitDejeuner['inclus'] is bool
              ? petitDejeuner['inclus'] as bool
              : null,
    );
  }
}

Map<String, dynamic> _map(Object? value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return const {};
}

List<Map<String, dynamic>> _items(Object? value) {
  if (value is! List) return const [];
  return value.whereType<Map>().map((item) => _map(item)).toList();
}

List<Map<String, dynamic>> _collection(Object? value) {
  if (value is List) return _items(value);
  final json = _map(value);
  return _items(json['resultats'] ??
      json['demandes'] ??
      json['requests'] ??
      json['data']);
}

int? _integer(Object? value) =>
    value is num ? value.toInt() : int.tryParse('$value');
num? _number(Object? value) => value is num ? value : num.tryParse('$value');
