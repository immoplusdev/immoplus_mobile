import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_places_flutter/model/place_details.dart';
import 'package:immoplus/app/core/config/injection.dart';

import 'dio_client_exception.dart';
import 'model/autocomplete_response.dart';
import 'places_api_provider.dart';

class PlacesApiRepository {
  final dio = getIt<Dio>();

  Future<PlaceDetails> getPlaceDetails({required String placeId}) async {
    try {
      final response = await dio.get<Map<String, dynamic>>(
        'https://maps.googleapis.com/maps/api/place/details/json',
        queryParameters: {
          'place_id': placeId,
          'key': dotenv.env['GOOGLE_API_KEY']!,
          'language': 'fr',
          'fields': 'geometry,formatted_address,name',
        },
      );
      final data = response.data ?? const <String, dynamic>{};
      final status = data['status']?.toString();
      if (status != 'OK') {
        final message = data['error_message']?.toString();
        throw PlacesApiException(
          message?.isNotEmpty == true
              ? message!
              : 'Google Places a renvoyé le statut ${status ?? 'inconnu'}.',
        );
      }
      final result = data['result'];
      if (result is! Map<String, dynamic>) {
        throw const PlacesApiException(
          'Google Places n’a pas renvoyé les détails de ce lieu.',
        );
      }
      final geometry = result['geometry'];
      final geometryMap = geometry is Map
          ? Map<String, dynamic>.from(geometry)
          : const <String, dynamic>{};
      final location = geometryMap['location'];
      final locationMap = location is Map
          ? Map<String, dynamic>.from(location)
          : const <String, dynamic>{};
      final lat = _toDouble(locationMap['lat']);
      final lng = _toDouble(locationMap['lng']);

      return PlaceDetails(
        status: status,
        result: Result(
          formattedAddress: result['formatted_address']?.toString(),
          name: result['name']?.toString(),
          placeId: result['place_id']?.toString(),
          geometry: (lat != null && lng != null)
              ? Geometry(location: Location(lat: lat, lng: lng))
              : null,
        ),
      );
    } on DioException catch (dioException) {
      throw DioClientException(dioException);
    }
  }

  double? _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }

  Future<AutocompleteResponse> getPlaceAutocomplete(
      {required String input, String? sessionToken}) async {
    try {
      final response = await PlacesApiProvider(dio).getPlaceAutocomplete(
          input: input,
          key: dotenv.env['GOOGLE_API_KEY']!,
          sessiontoken: sessionToken);
      return _parsePlacesAutocompleteResponse(response);
    } on DioException catch (dioException) {
      throw DioClientException(dioException);
    }
  }

  AutocompleteResponse _parsePlacesAutocompleteResponse(
      AutocompleteResponse data) {
    data.predictions?.forEach((element) => element.reference = null);
    return data;
  }
}

class PlacesApiException implements Exception {
  final String message;

  const PlacesApiException(this.message);

  @override
  String toString() => message;
}
