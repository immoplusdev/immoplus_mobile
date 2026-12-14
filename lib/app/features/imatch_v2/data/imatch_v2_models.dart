import 'package:immoplus/app/utils/utils.dart';

/// Helpers défensifs de parsing JSON pour tolérer les variations backend.
Map<String, dynamic> _asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return const <String, dynamic>{};
}

List<dynamic> _asList(dynamic value) {
  if (value is List) return value;
  return const <dynamic>[];
}

String _asString(dynamic value, [String fallback = '']) {
  if (value == null) return fallback;
  final s = value.toString().trim();
  return s.isEmpty ? fallback : s;
}

String? _asNullableString(dynamic value) {
  if (value == null) return null;
  final s = value.toString().trim();
  return s.isEmpty ? null : s;
}

int? _asInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

double? _asDouble(dynamic value) {
  if (value == null) return null;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

bool _asBool(dynamic value, [bool fallback = false]) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final lower = value.toLowerCase();
    if (lower == 'true' || lower == '1') return true;
    if (lower == 'false' || lower == '0') return false;
  }
  return fallback;
}

DateTime? _asDateTime(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  return DateTime.tryParse(value.toString());
}

/// ───────────────────────────────────────────────────────────────────────────
/// 1. Configuration dynamique du parcours (`GET /v2/reverse-searches/journey-config`)
/// ───────────────────────────────────────────────────────────────────────────

class JourneyConfigModel {
  final String intent;
  final JourneyEntryConfig entry;
  final List<JourneyFieldConfig> fields;
  final JourneyDeckConfig deck;

  const JourneyConfigModel({
    required this.intent,
    required this.entry,
    required this.fields,
    required this.deck,
  });

  factory JourneyConfigModel.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map ? _asMap(json['data']) : json;
    return JourneyConfigModel(
      intent: _asString(data['intent'], 'STAY'),
      entry: JourneyEntryConfig.fromJson(_asMap(data['entry'])),
      fields: _asList(data['fields'])
          .map((e) => JourneyFieldConfig.fromJson(_asMap(e)))
          .toList(),
      deck: JourneyDeckConfig.fromJson(_asMap(data['deck'])),
    );
  }

  /// Configuration par défaut utilisée si le réseau est indisponible.
  factory JourneyConfigModel.fallbackStay() {
    return const JourneyConfigModel(
      intent: 'STAY',
      entry: JourneyEntryConfig(
        label: 'Réserver une résidence',
        submitLabel: 'Voir ce qui est libre',
        helperText:
            "Rien n'est débité. Vous payez seulement le logement que vous acceptez.",
      ),
      fields: [
        JourneyFieldConfig(key: 'communeId', type: 'SELECT', required: true),
        JourneyFieldConfig(key: 'checkIn', type: 'DATE', required: true),
        JourneyFieldConfig(key: 'checkOut', type: 'DATE', required: true),
        JourneyFieldConfig(key: 'guests', type: 'INTEGER', min: 1, max: 20),
        JourneyFieldConfig(key: 'budgetMin', type: 'AMOUNT', currency: 'XOF'),
        JourneyFieldConfig(key: 'budgetMax', type: 'AMOUNT', currency: 'XOF'),
      ],
      deck: JourneyDeckConfig(
        passLabel: 'Passer',
        likeLabel: "Ce séjour m'intéresse",
        payLabel: 'Payer pour confirmer',
      ),
    );
  }

  JourneyFieldConfig? fieldByKey(String key) {
    for (final field in fields) {
      if (field.key == key) return field;
    }
    return null;
  }
}

class JourneyEntryConfig {
  final String label;
  final String submitLabel;
  final String helperText;

  const JourneyEntryConfig({
    required this.label,
    required this.submitLabel,
    required this.helperText,
  });

  factory JourneyEntryConfig.fromJson(Map<String, dynamic> json) {
    return JourneyEntryConfig(
      label: _asString(json['label'], 'Réserver une résidence'),
      submitLabel: _asString(json['submitLabel'], 'Voir ce qui est libre'),
      helperText: _asString(
        json['helperText'],
        "Rien n'est débité. Vous payez seulement le logement que vous acceptez.",
      ),
    );
  }
}

class JourneyFieldOption {
  final String value;
  final String label;

  const JourneyFieldOption({required this.value, required this.label});

  factory JourneyFieldOption.fromJson(Map<String, dynamic> json) {
    return JourneyFieldOption(
      value: _asString(json['value'] ?? json['id']),
      label: _asString(json['label'] ?? json['name'] ?? json['value']),
    );
  }
}

class JourneyFieldConfig {
  final String key;
  final String type; // SELECT, DATE, AMOUNT, INTEGER, LOCATION, TEXT...
  final String? label;
  final bool required;
  final int? min;
  final int? max;
  final String? currency;
  final List<JourneyFieldOption> options;

  const JourneyFieldConfig({
    required this.key,
    required this.type,
    this.label,
    this.required = false,
    this.min,
    this.max,
    this.currency,
    this.options = const [],
  });

  factory JourneyFieldConfig.fromJson(Map<String, dynamic> json) {
    return JourneyFieldConfig(
      key: _asString(json['key']),
      type: _asString(json['type'], 'TEXT').toUpperCase(),
      label: _asNullableString(json['label']),
      required: _asBool(json['required']),
      min: _asInt(json['min']),
      max: _asInt(json['max']),
      currency: _asNullableString(json['currency']),
      options: _asList(json['options'])
          .map((e) => JourneyFieldOption.fromJson(_asMap(e)))
          .toList(),
    );
  }
}

class JourneyDeckConfig {
  final String passLabel;
  final String likeLabel;
  final String payLabel;

  const JourneyDeckConfig({
    required this.passLabel,
    required this.likeLabel,
    required this.payLabel,
  });

  factory JourneyDeckConfig.fromJson(Map<String, dynamic> json) {
    return JourneyDeckConfig(
      passLabel: _asString(json['passLabel'], 'Passer'),
      likeLabel: _asString(json['likeLabel'], "Ce séjour m'intéresse"),
      payLabel: _asString(json['payLabel'], 'Payer pour confirmer'),
    );
  }
}

/// ───────────────────────────────────────────────────────────────────────────
/// 2. Critères STAY & Chips
/// ───────────────────────────────────────────────────────────────────────────

class ImatchCriteria {
  final String? communeId;
  final String? address;
  final String? cityName;
  final double? latitude;
  final double? longitude;
  final DateTime? checkIn;
  final DateTime? checkOut;
  final int guests;
  final int? budgetMin;
  final int? budgetMax;

  const ImatchCriteria({
    this.communeId,
    this.address,
    this.cityName,
    this.latitude,
    this.longitude,
    this.checkIn,
    this.checkOut,
    this.guests = 2,
    this.budgetMin,
    this.budgetMax,
  });

  bool get hasLocation =>
      (communeId != null && communeId!.isNotEmpty) ||
      (address != null && address!.isNotEmpty) ||
      (cityName != null && cityName!.isNotEmpty) ||
      (latitude != null && longitude != null);

  bool get hasDates =>
      checkIn != null && checkOut != null && checkOut!.isAfter(checkIn!);

  int get nights => hasDates ? checkOut!.difference(checkIn!).inDays : 0;

  bool get isReadyToSubmit => hasLocation && hasDates;

  String get displayCity {
    if (cityName != null && cityName!.isNotEmpty) return cityName!;
    if (address != null && address!.isNotEmpty) {
      return address!.split(',').first.trim();
    }
    return 'Cocody';
  }

  ImatchCriteria copyWith({
    String? communeId,
    String? address,
    String? cityName,
    double? latitude,
    double? longitude,
    DateTime? checkIn,
    DateTime? checkOut,
    int? guests,
    int? budgetMin,
    int? budgetMax,
    bool clearBudget = false,
  }) {
    return ImatchCriteria(
      communeId: communeId ?? this.communeId,
      address: address ?? this.address,
      cityName: cityName ?? this.cityName,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      checkIn: checkIn ?? this.checkIn,
      checkOut: checkOut ?? this.checkOut,
      guests: guests ?? this.guests,
      budgetMin: clearBudget ? null : (budgetMin ?? this.budgetMin),
      budgetMax: clearBudget ? null : (budgetMax ?? this.budgetMax),
    );
  }

  factory ImatchCriteria.fromJson(
    Map<String, dynamic> json, {
    String? fallbackCityName,
  }) {
    final communeId = _asNullableString(json['communeId']);
    final address = _asNullableString(json['address']);
    final cityName = _asNullableString(json['cityName']) ??
        _asNullableString(json['communeName']) ??
        _asNullableString(json['commune']) ??
        fallbackCityName;
    return ImatchCriteria(
      communeId: communeId,
      address: address,
      cityName: cityName,
      latitude: _asDouble(json['latitude'] ?? json['lat']),
      longitude: _asDouble(json['longitude'] ?? json['lng']),
      checkIn: _asDateTime(json['checkIn']),
      checkOut: _asDateTime(json['checkOut']),
      guests: _asInt(json['guests']) ?? 2,
      budgetMin: _asInt(json['budgetMin']),
      budgetMax: _asInt(json['budgetMax']),
    );
  }

  Map<String, dynamic> toPatchPayload() {
    String fmtDate(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    return {
      if (communeId != null && communeId!.isNotEmpty) 'communeId': communeId,
      if (address != null && address!.isNotEmpty) 'address': address,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (checkIn != null) 'checkIn': fmtDate(checkIn!),
      if (checkOut != null) 'checkOut': fmtDate(checkOut!),
      'guests': guests.clamp(1, 20),
      if (budgetMin != null && budgetMin! > 0) 'budgetMin': budgetMin,
      if (budgetMax != null && budgetMax! > 0) 'budgetMax': budgetMax,
    };
  }
}

class ImatchCriteriaChip {
  final String key;
  final String label;
  final String? value;

  const ImatchCriteriaChip({
    required this.key,
    required this.label,
    this.value,
  });

  factory ImatchCriteriaChip.fromJson(Map<String, dynamic> json) {
    return ImatchCriteriaChip(
      key: _asString(json['key'] ?? json['type']),
      label: _asString(json['label'] ?? json['value']),
      value: _asNullableString(json['value']),
    );
  }
}

/// ───────────────────────────────────────────────────────────────────────────
/// 3. Session Imatch V2
/// ───────────────────────────────────────────────────────────────────────────

class ImatchSessionModel {
  final String sessionId;
  final String? guestToken;
  final String status;
  final ImatchCriteria criteria;
  final List<ImatchCriteriaChip> criteriaChips;
  final ImatchWaveModel? activeWave;
  final int remainingCards;
  final String? nextAction;
  final ImatchPaymentResult? activePayment;

  const ImatchSessionModel({
    required this.sessionId,
    this.guestToken,
    required this.status,
    required this.criteria,
    this.criteriaChips = const [],
    this.activeWave,
    this.remainingCards = 0,
    this.nextAction,
    this.activePayment,
  });

  factory ImatchSessionModel.fromJson(
    Map<String, dynamic> json, {
    String? fallbackCityName,
  }) {
    final data = json['data'] is Map ? _asMap(json['data']) : json;
    final rawWave = data['activeWave'] ?? data['currentWave'] ?? data['wave'];
    final rawPayment =
        data['activePayment'] ?? data['pendingPayment'] ?? data['payment'];

    return ImatchSessionModel(
      sessionId: _asString(data['sessionId'] ?? data['id']),
      guestToken: _asNullableString(data['guestToken']),
      status: _asString(data['status'], 'COLLECTING_CRITERIA'),
      criteria: ImatchCriteria.fromJson(
        _asMap(data['criteria']),
        fallbackCityName: fallbackCityName,
      ),
      criteriaChips: _asList(data['criteriaChips'])
          .map((e) => ImatchCriteriaChip.fromJson(_asMap(e)))
          .toList(),
      activeWave:
          rawWave is Map ? ImatchWaveModel.fromJson(_asMap(rawWave)) : null,
      remainingCards:
          _asInt(data['remainingCards'] ?? data['remainingCount']) ?? 0,
      nextAction: _asNullableString(data['nextAction']),
      activePayment: rawPayment is Map
          ? ImatchPaymentResult.fromJson(_asMap(rawPayment))
          : null,
    );
  }
}

/// ───────────────────────────────────────────────────────────────────────────
/// 4. Vague (Wave), Cartes (Cards) & Propositions (Proposals)
/// ───────────────────────────────────────────────────────────────────────────

class ImatchWaveModel {
  final String waveId;
  final String source;
  final List<ImatchCardModel> cards;
  final int remainingCount;
  final bool hasMoreConfirmedStock;
  final List<ImatchProposalModel> proposals;

  const ImatchWaveModel({
    required this.waveId,
    required this.source,
    required this.cards,
    this.remainingCount = 0,
    this.hasMoreConfirmedStock = false,
    this.proposals = const [],
  });

  factory ImatchWaveModel.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map ? _asMap(json['data']) : json;
    final continuation = _asMap(data['continuation']);
    final stock = _asMap(data['stock']);
    final cardsList = _asList(data['cards'])
        .map((e) => ImatchCardModel.fromJson(_asMap(e)))
        .toList();

    final proposalsRaw = continuation['proposals'] ?? data['proposals'];
    final proposalsList = _asList(proposalsRaw)
        .map((e) => ImatchProposalModel.fromJson(_asMap(e)))
        .toList();

    final remaining = _asInt(
          data['remainingCards'] ??
              continuation['remainingCards'] ??
              continuation['remainingCount'] ??
              continuation['remainingConfirmedCount'] ??
              stock['remainingCount'] ??
              data['remainingCount'] ??
              data['remainingConfirmedCount'],
        ) ??
        0;

    final continuationType = _asString(continuation['type']);
    final hasMore = continuationType == 'LOAD_NEXT_CONFIRMED_WAVE' ||
        _asBool(
          continuation['canContinue'] ??
              continuation['hasMore'] ??
              data['hasMore'],
          remaining > 0 && continuationType != 'NO_CONFIRMED_STOCK',
        );

    return ImatchWaveModel(
      waveId: _asString(data['waveId'] ?? data['id']),
      source: _asString(data['source'], 'INITIAL'),
      cards: cardsList,
      remainingCount: remaining,
      hasMoreConfirmedStock: hasMore,
      proposals: proposalsList,
    );
  }
}

class ImatchCardLocation {
  final String city;
  final String? district;
  final double? distanceKm;

  const ImatchCardLocation({
    required this.city,
    this.district,
    this.distanceKm,
  });

  String get displayLine {
    final parts = <String>[
      if (city.isNotEmpty) city,
      if (district != null &&
          district!.isNotEmpty &&
          district!.toLowerCase() != city.toLowerCase())
        district!,
      if (distanceKm != null) '${distanceKm!.toStringAsFixed(1)} km',
    ];
    return parts.join(' · ');
  }

  factory ImatchCardLocation.fromJson(Map<String, dynamic> json) {
    return ImatchCardLocation(
      city: _asString(json['city'] ?? json['commune'] ?? json['ville']),
      district: _asNullableString(
        json['district'] ??
            json['quartier'] ??
            json['neighborhood'] ??
            json['address'],
      ),
      distanceKm: _asDouble(json['distanceKm'] ?? json['distance']),
    );
  }
}

class ImatchCardPricing {
  final int nightly;
  final int total;
  final int nights;
  final String currency;

  const ImatchCardPricing({
    required this.nightly,
    required this.total,
    required this.nights,
    this.currency = 'XOF',
  });

  factory ImatchCardPricing.fromJson(Map<String, dynamic> json) {
    final nightly = _asInt(json['nightly'] ?? json['pricePerNight']) ?? 0;
    final nights = _asInt(json['nights'] ?? json['days']) ?? 1;
    final total =
        _asInt(json['total'] ?? json['totalAmount']) ?? (nightly * nights);
    return ImatchCardPricing(
      nightly: nightly,
      total: total,
      nights: nights > 0 ? nights : 1,
      currency: _asString(json['currency'], 'XOF'),
    );
  }
}

class ImatchCardAvailability {
  final String label;
  final DateTime? checkedAt;
  final String? subtitle;

  const ImatchCardAvailability({
    required this.label,
    this.checkedAt,
    this.subtitle,
  });

  String get confirmedAgoLabel {
    if (subtitle != null && subtitle!.isNotEmpty) return subtitle!;
    if (checkedAt == null) return 'Confirmé à l\'instant';
    final diff = DateTime.now().difference(checkedAt!);
    if (diff.inMinutes < 1) return 'Confirmé à l\'instant';
    if (diff.inMinutes < 60) return 'Confirmé il y a ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'Confirmé il y a ${diff.inHours} h';
    return 'Confirmé il y a ${diff.inDays} j';
  }

  factory ImatchCardAvailability.fromJson(Map<String, dynamic> json) {
    return ImatchCardAvailability(
      label: _asString(json['label'], 'Libre pour vos dates'),
      checkedAt: _asDateTime(json['checkedAt']),
      subtitle: _asNullableString(json['subtitle']),
    );
  }
}

class ImatchCardStay {
  final DateTime? checkIn;
  final DateTime? checkOut;
  final int? guests;

  const ImatchCardStay({
    this.checkIn,
    this.checkOut,
    this.guests,
  });

  factory ImatchCardStay.fromJson(Map<String, dynamic> json) {
    return ImatchCardStay(
      checkIn: _asDateTime(json['checkIn']),
      checkOut: _asDateTime(json['checkOut']),
      guests: _asInt(json['guests']),
    );
  }
}

class ImatchCardModel {
  final String listingId;
  final String title;
  final ImatchCardLocation location;
  final int? maxGuests;
  final List<String> amenities;
  final ImatchCardPricing pricing;
  final ImatchCardAvailability availability;
  final ImatchCardStay? stay;
  final List<String> imageUrls;
  final bool isSaved;

  const ImatchCardModel({
    required this.listingId,
    required this.title,
    required this.location,
    this.maxGuests,
    this.amenities = const [],
    required this.pricing,
    required this.availability,
    this.stay,
    this.imageUrls = const [],
    this.isSaved = false,
  });

  ImatchCardModel copyWith({bool? isSaved}) {
    return ImatchCardModel(
      listingId: listingId,
      title: title,
      location: location,
      maxGuests: maxGuests,
      amenities: amenities,
      pricing: pricing,
      availability: availability,
      stay: stay,
      imageUrls: imageUrls,
      isSaved: isSaved ?? this.isSaved,
    );
  }

  /// Chips affichées sur la carte (capacité + équipements).
  List<String> get highlightTags {
    final tags = <String>[];
    if (maxGuests != null && maxGuests! > 0) {
      tags.add('$maxGuests voyageur${maxGuests! > 1 ? 's' : ''}');
    }
    for (final a in amenities) {
      if (a.trim().isNotEmpty && tags.length < 4) {
        tags.add(a.trim());
      }
    }
    return tags;
  }

  factory ImatchCardModel.fromJson(Map<String, dynamic> json) {
    final capacityMap = _asMap(json['capacity']);
    final maxGuests = _asInt(
      capacityMap['guests'] ??
          capacityMap['maxGuests'] ??
          json['maxGuests'] ??
          json['capacity'],
    );

    // Extraction tolérante des images (URLs absolues ou IDs d'images ImmoPlus)
    final rawImages = <String>[];
    void addImg(dynamic v) {
      if (v == null) return;
      if (v is String && v.trim().isNotEmpty) {
        final s = v.trim();
        rawImages.add(
          s.startsWith('http://') || s.startsWith('https://')
              ? s
              : Utils.getImagePath(id: s),
        );
      } else if (v is Map) {
        final m = _asMap(v);
        addImg(m['url'] ?? m['src'] ?? m['id'] ?? m['path']);
      }
    }

    addImg(json['coverImage'] ?? json['miniature'] ?? json['thumbnail']);
    for (final item
        in _asList(json['images'] ?? json['photos'] ?? json['media'])) {
      addImg(item);
    }
    final dedupImages = rawImages.toSet().toList();

    final amenitiesRaw = _asList(json['amenities']);
    final amenities = amenitiesRaw
        .map((e) {
          if (e is String) return e;
          if (e is Map) {
            final m = _asMap(e);
            return _asString(m['label'] ?? m['name'] ?? m['title']);
          }
          return '';
        })
        .where((e) => e.isNotEmpty)
        .toList();

    final stayMap = _asMap(json['stay']);

    return ImatchCardModel(
      listingId:
          _asString(json['listingId'] ?? json['id'] ?? json['residenceId']),
      title:
          _asString(json['title'] ?? json['name'] ?? json['nom'], 'Résidence'),
      location: ImatchCardLocation.fromJson(_asMap(json['location'])),
      maxGuests: maxGuests,
      amenities: amenities,
      pricing: ImatchCardPricing.fromJson(_asMap(json['pricing'])),
      availability:
          ImatchCardAvailability.fromJson(_asMap(json['availability'])),
      stay: stayMap.isEmpty ? null : ImatchCardStay.fromJson(stayMap),
      imageUrls: dedupImages,
      isSaved: _asBool(json['isSaved']),
    );
  }
}

class ImatchProposalModel {
  final String proposalId;
  final String type;
  final String label;
  final DateTime? checkIn;
  final DateTime? checkOut;
  final int availableCount;

  const ImatchProposalModel({
    required this.proposalId,
    required this.type,
    required this.label,
    this.checkIn,
    this.checkOut,
    this.availableCount = 0,
  });

  factory ImatchProposalModel.fromJson(Map<String, dynamic> json) {
    final patch = _asMap(json['criteriaPatch']);
    return ImatchProposalModel(
      proposalId: _asString(json['proposalId'] ?? json['id']),
      type: _asString(json['type'], 'DATE_SHIFT'),
      label: _asString(json['label'], 'Voir pour demain'),
      checkIn: _asDateTime(patch['checkIn']),
      checkOut: _asDateTime(patch['checkOut']),
      availableCount: _asInt(json['availableCount']) ?? 0,
    );
  }
}

class ImatchProposalDecisionResult {
  final String proposalId;
  final String decision;
  final String? nextAction;

  const ImatchProposalDecisionResult({
    required this.proposalId,
    required this.decision,
    this.nextAction,
  });

  factory ImatchProposalDecisionResult.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map ? _asMap(json['data']) : json;
    return ImatchProposalDecisionResult(
      proposalId: _asString(data['proposalId']),
      decision: _asString(data['decision']),
      nextAction: _asNullableString(data['nextAction']),
    );
  }
}

/// ───────────────────────────────────────────────────────────────────────────
/// 5. Paiement V2 (`POST /v2/reverse-searches/sessions/:id/cards/:listingId/payment`)
/// ───────────────────────────────────────────────────────────────────────────

class ImatchPaymentResult {
  final String? reservationId;
  final String? paymentId;
  final int amountDue;
  final String paymentStatus;
  final String? paymentUrl;
  final String? paystackReference;
  final String? paystackAccessCode;
  final DateTime? paymentExpiresAt;
  final Map<String, dynamic> raw;

  const ImatchPaymentResult({
    this.reservationId,
    this.paymentId,
    required this.amountDue,
    required this.paymentStatus,
    this.paymentUrl,
    this.paystackReference,
    this.paystackAccessCode,
    this.paymentExpiresAt,
    this.raw = const {},
  });

  bool get hasActiveHold =>
      paymentExpiresAt != null && paymentExpiresAt!.isAfter(DateTime.now());

  factory ImatchPaymentResult.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map ? _asMap(json['data']) : json;
    final reservation = _asMap(data['reservation']);
    final payment = _asMap(data['payment']);

    return ImatchPaymentResult(
      reservationId: _asNullableString(
        data['reservationId'] ?? reservation['id'] ?? data['itemId'],
      ),
      paymentId: _asNullableString(data['paymentId'] ?? payment['id']),
      amountDue: _asInt(data['amountDue'] ?? data['amount']) ?? 0,
      paymentStatus: _asString(data['paymentStatus'], 'PAYMENT_REQUIRED'),
      paymentUrl: _asNullableString(
        data['paymentUrl'] ??
            data['authorizationUrl'] ??
            payment['paymentUrl'] ??
            payment['authorizationUrl'],
      ),
      paystackReference: _asNullableString(
        data['paystackReference'] ??
            data['reference'] ??
            payment['paystackReference'] ??
            payment['reference'],
      ),
      paystackAccessCode: _asNullableString(
        data['paystackAccessCode'] ?? payment['paystackAccessCode'],
      ),
      paymentExpiresAt: _asDateTime(data['paymentExpiresAt']),
      raw: data,
    );
  }
}
