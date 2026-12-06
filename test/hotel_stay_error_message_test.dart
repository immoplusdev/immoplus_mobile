import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immoplus/app/features/hotel/pages/hotel_stays_page.dart';

void main() {
  final request = RequestOptions(path: '/pms/hotels/reservations');

  test('distinguishes a missing hotel service from a server failure', () {
    final missing = DioException(
      requestOptions: request,
      response: Response(requestOptions: request, statusCode: 404),
    );
    final failing = DioException(
      requestOptions: request,
      response: Response(requestOptions: request, statusCode: 503),
    );

    expect(hotelStayErrorMessage(missing), contains('(404)'));
    expect(hotelStayErrorMessage(failing), contains('(503)'));
  });

  test(
      'explains a connection failure without claiming the API route is missing',
      () {
    final offline = DioException(
      requestOptions: request,
      type: DioExceptionType.connectionError,
    );

    expect(hotelStayErrorMessage(offline), contains('Connexion indisponible'));
  });
}
