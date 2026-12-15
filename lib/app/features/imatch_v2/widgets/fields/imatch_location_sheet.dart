import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:immoplus/app/data/constants/home_location_items.dart';
import 'package:immoplus/app/data/models/remote/configs/commune_model.dart';
import 'package:immoplus/app/data/repositories/config_repository.dart';
import 'package:immoplus/app/design_system/design_system.dart';
import 'package:immoplus/app/features/location_module/data/model/autocomplete_response.dart';
import 'package:immoplus/app/features/location_module/data/places_api_repository.dart';

/// Résultat retourné par la sélection d'adresse Google Autocomplete / Zone.
class ImatchLocationSelection {
  final String? communeId;
  final String address;
  final String cityName;
  final double latitude;
  final double longitude;

  const ImatchLocationSelection({
    this.communeId,
    required this.address,
    required this.cityName,
    required this.latitude,
    required this.longitude,
  });
}

class _PopularZonePreset {
  final String? communeId;
  final String cityName;
  final String address;
  final double lat;
  final double lng;

  const _PopularZonePreset(
    this.communeId,
    this.cityName,
    this.address,
    this.lat,
    this.lng,
  );
}

const List<_PopularZonePreset> _kAbidjanPresets = [
  _PopularZonePreset(
    '8bb446ea-a507-11ef-8b44-0e595bc2ce41',
    'Cocody',
    "Cocody, Abidjan, Côte d'Ivoire",
    5.3599,
    -3.9868,
  ),
  _PopularZonePreset(
    '8bb498f3-a507-11ef-8b44-0e595bc2ce41',
    'Marcory',
    "Marcory, Abidjan, Côte d'Ivoire",
    5.3028,
    -3.9869,
  ),
  _PopularZonePreset(
    '8bb48973-a507-11ef-8b44-0e595bc2ce41',
    'Plateau',
    "Le Plateau, Abidjan, Côte d'Ivoire",
    5.3235,
    -4.0206,
  ),
  _PopularZonePreset(
    '8bb446ea-a507-11ef-8b44-0e595bc2ce41',
    'Riviera',
    "Riviera, Cocody, Abidjan, Côte d'Ivoire",
    5.3600,
    -3.9600,
  ),
  _PopularZonePreset(
    '8bb47716-a507-11ef-8b44-0e595bc2ce41',
    'Yopougon',
    "Yopougon, Abidjan, Côte d'Ivoire",
    5.3364,
    -4.0831,
  ),
  _PopularZonePreset(
    '8bb4a496-a507-11ef-8b44-0e595bc2ce41',
    'Treichville',
    "Treichville, Abidjan, Côte d'Ivoire",
    5.3016,
    -4.0056,
  ),
  _PopularZonePreset(
    '8bb4b588-a507-11ef-8b44-0e595bc2ce41',
    'Koumassi',
    "Koumassi, Abidjan, Côte d'Ivoire",
    5.2981,
    -3.9519,
  ),
  _PopularZonePreset(
    '8bb4c15a-a507-11ef-8b44-0e595bc2ce41',
    'Port-Bouët',
    "Port-Bouët, Abidjan, Côte d'Ivoire",
    5.2564,
    -3.9264,
  ),
  _PopularZonePreset(
    '8bb4b211-a507-11ef-8b44-0e595bc2ce41',
    'Abobo',
    "Abobo, Abidjan, Côte d'Ivoire",
    5.4161,
    -4.0159,
  ),
  _PopularZonePreset(
    '55a42f68-2867-11f1-a056-661ac3bf2f34',
    'Adjamé',
    "Adjamé, Abidjan, Côte d'Ivoire",
    5.3519,
    -4.0232,
  ),
  _PopularZonePreset(
    '8bb68343-a507-11ef-8b44-0e595bc2ce41',
    'Bingerville',
    "Bingerville, Abidjan, Côte d'Ivoire",
    5.3558,
    -3.8854,
  ),
  _PopularZonePreset(
    '8bb80dca-a507-11ef-8b44-0e595bc2ce41',
    'Bonoua',
    "Bonoua, Côte d'Ivoire",
    5.2725,
    -3.5963,
  ),
];

/// Sheet réutilisable pour le champ Adresse / Ville (Google Autocomplete).
class ImatchLocationSheet extends StatefulWidget {
  final String? initialQuery;

  const ImatchLocationSheet({super.key, this.initialQuery});

  static Future<ImatchLocationSelection?> show(
    BuildContext context, {
    String? initialQuery,
  }) {
    return showModalBottomSheet<ImatchLocationSelection>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ImatchLocationSheet(initialQuery: initialQuery),
    );
  }

  @override
  State<ImatchLocationSheet> createState() => _ImatchLocationSheetState();
}

class _ImatchLocationSheetState extends State<ImatchLocationSheet> {
  final TextEditingController _controller = TextEditingController();
  final PlacesApiRepository _placesRepo = PlacesApiRepository();
  Timer? _debounce;
  List<CustomPrediction> _predictions = [];
  bool _isSearching = false;
  bool _isFetchingDetails = false;

  static List<CommuneModel>? _cachedCommunes;

  @override
  void initState() {
    super.initState();
    if (widget.initialQuery != null && widget.initialQuery!.isNotEmpty) {
      _controller.text = widget.initialQuery!;
    }
    _preloadCommunes();
  }

  Future<void> _preloadCommunes() async {
    if (_cachedCommunes != null && _cachedCommunes!.isNotEmpty) return;
    try {
      final res = await ConfigRepository().getCommunes(page: 1, perPage: 200);
      _cachedCommunes = res.data;
    } catch (_) {
      // Fallback sur les presets locaux
    }
  }

  String _normalize(String s) {
    return s
        .toLowerCase()
        .replaceAll(RegExp(r'[éèêë]'), 'e')
        .replaceAll(RegExp(r'[àâä]'), 'a')
        .replaceAll(RegExp(r'[îï]'), 'i')
        .replaceAll(RegExp(r'[ôö]'), 'o')
        .replaceAll(RegExp(r'[ùûü]'), 'u')
        .replaceAll('ç', 'c')
        .trim();
  }

  String? _resolveCommuneId(String address, String cityName) {
    final normAddr = _normalize(address);
    final normCity = _normalize(cityName);

    // 1. Chercher dans la liste des communes chargées depuis /communes
    final communes = _cachedCommunes ?? const <CommuneModel>[];
    for (final c in communes) {
      final normName = _normalize(c.name);
      if (normName.isEmpty) continue;
      if (normCity == normName ||
          normCity.contains(normName) ||
          normAddr.contains(normName)) {
        return c.id;
      }
    }

    // 2. Fallback sur la liste statique des communes du projet (`kHomeLocationItems`)
    for (final item in kHomeLocationItems) {
      if (item.communeId == null || item.communeId!.isEmpty) continue;
      final normTitle = _normalize(item.title.split('(').first);
      if (normTitle.isNotEmpty &&
          (normCity.contains(normTitle) || normAddr.contains(normTitle))) {
        return item.communeId;
      }
    }

    // 3. Fallback sur les presets Abidjan connus
    for (final p in _kAbidjanPresets) {
      final normPreset = _normalize(p.cityName);
      if (p.communeId != null &&
          (normCity.contains(normPreset) || normAddr.contains(normPreset))) {
        return p.communeId;
      }
    }
    return null;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    final query = value.trim();
    if (query.length < 2) {
      setState(() {
        _predictions = [];
        _isSearching = false;
      });
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 350), () async {
      if (!mounted) return;
      setState(() => _isSearching = true);
      try {
        final response = await _placesRepo.getPlaceAutocomplete(input: query);
        if (!mounted) return;
        setState(() {
          _predictions = response.predictions ?? [];
          _isSearching = false;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() => _isSearching = false);
      }
    });
  }

  Future<void> _selectPrediction(CustomPrediction prediction) async {
    final placeId = prediction.placeId;
    if (placeId == null || placeId.isEmpty || _isFetchingDetails) return;
    setState(() => _isFetchingDetails = true);
    try {
      final details = await _placesRepo.getPlaceDetails(placeId: placeId);
      if (!mounted) return;
      final loc = details.result?.geometry?.location;
      if (loc != null && loc.lat != null && loc.lng != null) {
        final mainText = prediction.structuredFormatting?.mainText ?? '';
        final formatted = details.result?.formattedAddress ?? '';
        final fallbackDesc = prediction.description ?? '';
        final address = formatted.isNotEmpty ? formatted : fallbackDesc;
        final cityName =
            mainText.isNotEmpty ? mainText : address.split(',').first.trim();
        final resolvedCommuneId = _resolveCommuneId(address, cityName);
        Navigator.of(context, rootNavigator: true).pop(
          ImatchLocationSelection(
            communeId: resolvedCommuneId,
            address: address,
            cityName: cityName,
            latitude: loc.lat!,
            longitude: loc.lng!,
          ),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Les coordonnées de ce lieu sont indisponibles.'),
        ),
      );
    } catch (error, stackTrace) {
      debugPrint('Échec de récupération des détails Places : $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is PlacesApiException
                  ? error.message
                  : 'Impossible de récupérer ce lieu. Réessayez.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isFetchingDetails = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.82;
    return SafeArea(
      top: false,
      child: SizedBox(
        height: maxHeight,
        child: Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 14,
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
          ),
          child: Column(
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
                'Où cherchez-vous ?',
                style: AppTypography.font(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.black,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _controller,
                autofocus: true,
                onChanged: _onQueryChanged,
                decoration: InputDecoration(
                  hintText: 'Commune, quartier ou ville (ex: Cocody)',
                  prefixIcon: const Icon(Iconsax.search_normal, size: 20),
                  suffixIcon: _controller.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () {
                            _controller.clear();
                            _onQueryChanged('');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: const Color(0xFFF5F6FA),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              if (_isSearching || _isFetchingDetails) ...[
                const SizedBox(height: 10),
                const LinearProgressIndicator(minHeight: 2),
              ],
              const SizedBox(height: 14),
              Expanded(
                child: _predictions.isNotEmpty
                    ? ListView.separated(
                        itemCount: _predictions.length,
                        separatorBuilder: (_, __) => Divider(
                          height: 1,
                          color: Colors.grey.shade200,
                        ),
                        itemBuilder: (context, index) {
                          final item = _predictions[index];
                          final mainText =
                              item.structuredFormatting?.mainText ??
                                  item.description ??
                                  '';
                          final secondaryText =
                              item.structuredFormatting?.secondaryText ?? '';
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEEF1FF),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Iconsax.location,
                                size: 18,
                                color: AppColors.immoBrandPrimary,
                              ),
                            ),
                            title: Text(
                              mainText,
                              style: AppTypography.font(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: secondaryText.isNotEmpty
                                ? Text(
                                    secondaryText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.font(
                                      fontSize: 13,
                                      color: Colors.grey.shade600,
                                    ),
                                  )
                                : null,
                            onTap: () => _selectPrediction(item),
                          );
                        },
                      )
                    : ListView(
                        children: [
                          Text(
                            'Zones populaires',
                            style: AppTypography.font(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ..._kAbidjanPresets.map(
                            (zone) => ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF5F6FA),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Iconsax.location,
                                  size: 18,
                                  color: AppColors.black,
                                ),
                              ),
                              title: Text(
                                zone.cityName,
                                style: AppTypography.font(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                zone.address,
                                style: AppTypography.font(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                              onTap: () {
                                Navigator.of(context).pop(
                                  ImatchLocationSelection(
                                    communeId: zone.communeId,
                                    address: zone.address,
                                    cityName: zone.cityName,
                                    latitude: zone.lat,
                                    longitude: zone.lng,
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
