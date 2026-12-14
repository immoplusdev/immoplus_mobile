// Modèles du parrainage client (`/v2/referrals/...`).
// Parsing tolérant : un champ absent ou inattendu ne casse jamais l'écran.

int _toInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse('$value') ?? double.tryParse('$value')?.round() ?? 0;
}

double _toDouble(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse('$value') ?? 0;
}

DateTime? _toDate(Object? value) =>
    value == null ? null : DateTime.tryParse(value.toString())?.toLocal();

Map<String, dynamic> _unwrapData(Map<String, dynamic> json) {
  final data = json['data'];
  if (data is Map<String, dynamic>) return data;
  if (data is Map) return Map<String, dynamic>.from(data);
  return json;
}

/// Code personnel de parrainage client (`GET /v2/referrals/me/code`).
class ReferralCodeModel {
  const ReferralCodeModel({
    required this.code,
    required this.shareText,
  });

  final String code;
  final String shareText;

  factory ReferralCodeModel.fromJson(Map<String, dynamic> json) {
    final data = _unwrapData(json);
    final code = data['code']?.toString().trim() ?? '';
    final rawShare = data['shareText']?.toString().trim() ?? '';
    return ReferralCodeModel(
      code: code,
      shareText: rawShare.isNotEmpty
          ? rawShare
          : 'Utilise mon code $code pour obtenir 15 % sur ta réservation.',
    );
  }
}

/// Résultat de validation d'un code de parrainage (`POST /v2/referrals/validate`).
class ReferralValidationResult {
  const ReferralValidationResult({
    required this.valid,
    this.code,
    this.discountRate = 0,
    this.discountAmount = 0,
    this.amountBeforeDiscount = 0,
    this.amountAfterDiscount = 0,
    this.referrerUserId,
    this.reason,
  });

  final bool valid;
  final String? code;
  final double discountRate;
  final int discountAmount;
  final int amountBeforeDiscount;
  final int amountAfterDiscount;
  final String? referrerUserId;
  final String? reason;

  int get discountRatePercent => discountRate.round();

  factory ReferralValidationResult.invalid({String? reason, String? code}) {
    return ReferralValidationResult(
      valid: false,
      code: code,
      reason: reason,
    );
  }

  factory ReferralValidationResult.fromJson(Map<String, dynamic> json) {
    final data = _unwrapData(json);
    final isValid = data['valid'] == true;
    return ReferralValidationResult(
      valid: isValid,
      code: data['code']?.toString().trim(),
      discountRate: _toDouble(data['discountRate']),
      discountAmount: _toInt(data['discountAmount']),
      amountBeforeDiscount: _toInt(data['amountBeforeDiscount']),
      amountAfterDiscount: _toInt(data['amountAfterDiscount']),
      referrerUserId: data['referrerUserId']?.toString(),
      reason: data['reason']?.toString(),
    );
  }
}

/// Élément de récompense de parrainage client.
class ReferralRewardItem {
  const ReferralRewardItem({
    required this.reservationId,
    required this.amount,
    required this.status,
    this.createdAt,
  });

  final String reservationId;
  final int amount;
  final String status;
  final DateTime? createdAt;

  factory ReferralRewardItem.fromJson(Map<String, dynamic> json) {
    return ReferralRewardItem(
      reservationId: json['reservationId']?.toString() ?? '',
      amount: _toInt(json['amount']),
      status: json['status']?.toString() ?? '',
      createdAt: _toDate(json['createdAt']),
    );
  }
}

/// Récompenses de parrainage client (`GET /v2/referrals/me/rewards`).
class ReferralRewardsModel {
  const ReferralRewardsModel({
    required this.balance,
    required this.currency,
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
  });

  final int balance;
  final String currency;
  final List<ReferralRewardItem> items;
  final int page;
  final int limit;
  final int total;

  static const ReferralRewardsModel empty = ReferralRewardsModel(
    balance: 0,
    currency: 'XOF',
    items: [],
    page: 1,
    limit: 20,
    total: 0,
  );

  factory ReferralRewardsModel.fromJson(Map<String, dynamic> json) {
    final data = _unwrapData(json);
    final rawItems = data['items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) =>
                ReferralRewardItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <ReferralRewardItem>[];

    return ReferralRewardsModel(
      balance: _toInt(data['balance']),
      currency: data['currency']?.toString() ?? 'XOF',
      items: items,
      page: _toInt(data['page']) > 0 ? _toInt(data['page']) : 1,
      limit: _toInt(data['limit']) > 0 ? _toInt(data['limit']) : 20,
      total: _toInt(data['total']),
    );
  }
}
