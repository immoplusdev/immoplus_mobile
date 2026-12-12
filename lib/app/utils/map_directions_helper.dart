import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:map_launcher/map_launcher.dart';
import 'package:url_launcher/url_launcher.dart';

/// Helper centralisé pour ouvrir l'itinéraire vers une résidence ou un bien.
///
/// Priorise Google Maps (natif si installé, sinon URL universelle Google Maps
/// dans le navigateur) afin d'éviter les problèmes de routage d'Apple Maps sur
/// iOS, avec un filet de secours vers l'application de carte installée.
class MapDirectionsHelper {
  static Future<void> openDirections({
    required List<num>? coordinates,
    required String destinationTitle,
  }) async {
    if (coordinates == null || coordinates.length < 2) {
      EasyLoading.showToast('Position non disponible');
      return;
    }

    final latitude = coordinates[1].toDouble();
    final longitude = coordinates[0].toDouble();
    if (latitude == 0 && longitude == 0) {
      EasyLoading.showToast('Position non disponible');
      return;
    }

    final destination = Coords(latitude, longitude);

    // 1. Google Maps natif (fonctionne sur Android et sur iOS maintenant que
    //    `comgooglemaps` est bien déclaré dans `LSApplicationQueriesSchemes`).
    if (await MapLauncher.isMapAvailable(MapType.google) ?? false) {
      await MapLauncher.showDirections(
        mapType: MapType.google,
        destination: destination,
        destinationTitle: destinationTitle,
        directionsMode: DirectionsMode.driving,
      );
      return;
    }

    // 2. Fallback Google Maps universel (ouvre Google Maps web dans Safari ou
    //    l'app Google Maps via Universal Link sans tomber dans un itinéraire
    //    Apple Maps cassé).
    final googleMapsWebUri = Uri.https(
      'www.google.com',
      '/maps/dir/',
      {
        'api': '1',
        'destination': '$latitude,$longitude',
        'travelmode': 'driving',
      },
    );
    if (await canLaunchUrl(googleMapsWebUri)) {
      final launched = await launchUrl(
        googleMapsWebUri,
        mode: LaunchMode.externalApplication,
      );
      if (launched) return;
    }

    // 3. Dernier recours : première application de carte disponible (ex: Apple Maps)
    //    avec le mode voiture explicite (`dirflg=d`).
    final maps = await MapLauncher.installedMaps;
    if (maps.isNotEmpty) {
      await maps.first.showDirections(
        destination: destination,
        destinationTitle: destinationTitle,
        directionsMode: DirectionsMode.driving,
        extraParams: const {'dirflg': 'd'},
      );
    } else {
      EasyLoading.showToast("Aucune application de carte disponible.");
    }
  }
}
