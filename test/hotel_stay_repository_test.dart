import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immoplus/app/features/hotel/data/hotel_stay_repository.dart';

void main() {
  late Dio dio;
  late HotelStayRepository repository;
  final calls = <RequestOptions>[];

  setUp(() {
    calls.clear();
    dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      calls.add(options);
      final data = switch (options.path) {
        '/pms/hotels/reservations' => {
            'page': 1,
            'limit': 10,
            'total': 1,
            'resultats': [
              {
                'reservationId': 'res-1',
                'reference': 'RES-2026-001',
                'statut': 'departing',
                'hotel': {'hotelId': 'hotel-1', 'nom': 'Hôtel Exemple'},
                'checkInDate': '2026-12-10',
                'checkOutDate': '2026-12-12',
                'montantTotal': 30000,
                'acomptePaye': 10000,
                'devise': 'XOF',
              }
            ],
          },
        '/pms/hotels/hotel-1/reservations/res-1' => {
            'reservationId': 'res-1',
            'statut': 'terminee',
            'hotel': {'hotelId': 'hotel-1', 'nom': 'Hôtel Exemple'},
            'sejour': {
              'checkInDate': '2026-12-10',
              'checkOutDate': '2026-12-12',
            },
            'tarification': {
              'montantTotal': 30000,
              'devise': 'XOF',
              'petitDejeuner': {'inclus': true},
            },
            'paiement': {'acomptePaye': 10000},
            'checkin': {
              'statut': 'effectue',
              'checkinDate': '2026-12-10T14:00:00Z',
            },
            'checkout': {'statut': 'a_venir'},
          },
        '/pms/hotels/hotel-1/reservations/res-1/cancellation-quote' => {
            'refundAmount': 10000,
            'currency': 'XOF',
            'policy': 'Conditions applicables',
          },
        _ => <String, dynamic>{},
      };
      handler.resolve(Response(requestOptions: options, data: data));
    }));
    repository = HotelStayRepository(dio: dio);
  });

  test('reads the paginated customer history and its filter', () async {
    final page = await repository.getStays(page: 1, status: 'en_cours');

    expect(calls.single.path, '/pms/hotels/reservations');
    expect(calls.single.queryParameters,
        {'page': 1, 'limit': 10, 'statut': 'en_cours'});
    expect(page.total, 1);
    expect(page.results.single.hotelId, 'hotel-1');
    expect(page.results.single.status, 'departing');
  });

  test('keeps actual check-in and check-out statuses from the detail',
      () async {
    final stay = await repository.getStay('hotel-1', 'res-1');

    expect(stay.checkinStatus, 'effectue');
    expect(stay.checkoutStatus, 'a_venir');
    expect(stay.actualCheckinDate, '2026-12-10T14:00:00Z');
    expect(stay.checkInDate, '2026-12-10');
    expect(stay.amount, 30000);
    expect(stay.deposit, 10000);
    expect(stay.withBreakfast, isTrue);
    expect(stay.isCompleted, isTrue);
    expect(stay.canChangeOrCancel, isFalse);
    expect(stay.canRequestService, isFalse);
  });

  test('requests a quote before the cancellation route is called', () async {
    final quote = await repository.getCancellationQuote('hotel-1', 'res-1');
    expect(quote['refundAmount'], 10000);

    await repository.cancel('hotel-1', 'res-1', 'Changement de programme');
    expect(calls.last.method, 'POST');
    expect(
        calls.last.path, '/pms/hotels/hotel-1/reservations/res-1/cancellation');
    expect(calls.last.data, {'reason': 'Changement de programme'});
  });

  test('limits actions to the reservation statuses accepted by the API', () {
    HotelStay stay(String status) => HotelStay(
          reservationId: 'res-1',
          hotelId: 'hotel-1',
          hotelName: 'Hôtel Exemple',
          reference: 'RES-1',
          status: status,
        );

    expect(stay('confirmee').canChangeOrCancel, isTrue);
    expect(stay('confirmee').canRequestService, isTrue);
    expect(stay('en_cours').canRequestService, isTrue);
    expect(stay('en_cours').canChangeOrCancel, isFalse);
    expect(stay('terminee').isCompleted, isTrue);
    expect(stay('terminee').canRequestService, isFalse);
  });

  test('uses the customer stay routes for services and follow-up', () async {
    await repository.getBreakfast('hotel-1', 'res-1');
    await repository.getChangeRequests('hotel-1', 'res-1');
    await repository.requestChange('hotel-1', 'res-1', {
      'checkInDate': '2026-12-12',
      'checkOutDate': '2026-12-14',
      'avecPetitDejeuner': false,
      'demandesSpeciales': 'Arrivée tardive',
    });
    await repository.getRequests('hotel-1', 'res-1');
    await repository.createRequest('hotel-1', 'res-1', {
      'type': 'room_service',
      'title': 'Petit déjeuner en chambre',
      'description': 'Pour 8 h',
    });
    await repository.getInvoice('hotel-1', 'res-1');
    await repository.getReview('hotel-1', 'res-1');
    await repository.createReview('hotel-1', 'res-1', 5, 'Séjour agréable');

    expect(calls.map((call) => '${call.method} ${call.path}'), [
      'GET /pms/hotels/hotel-1/reservations/res-1/breakfast',
      'GET /pms/hotels/hotel-1/reservations/res-1/change-requests',
      'POST /pms/hotels/hotel-1/reservations/res-1/change-requests',
      'GET /pms/hotels/hotel-1/reservations/res-1/requests',
      'POST /pms/hotels/hotel-1/reservations/res-1/requests',
      'GET /pms/hotels/hotel-1/reservations/res-1/invoice',
      'GET /pms/hotels/hotel-1/reservations/res-1/review',
      'POST /pms/hotels/hotel-1/reservations/res-1/review',
    ]);
    expect(calls[2].data['checkInDate'], '2026-12-12');
    expect(calls.last.data, {'rating': 5, 'comment': 'Séjour agréable'});
  });
}
