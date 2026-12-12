import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Référence de paiement Paystack conservée localement jusqu'à un statut
/// terminal (`successful` ou `failed`) pour assurer la reprise après crash
/// ou fermeture de l'app (§4.4 du guide Paystack).
class PendingPaystackPayment {
  const PendingPaystackPayment({
    required this.collection,
    required this.itemId,
    required this.reference,
    this.paymentId,
    this.expiresAt,
  });

  final String collection;
  final String itemId;
  final String reference;
  final String? paymentId;
  final DateTime? expiresAt;

  bool get isExpired =>
      expiresAt != null && DateTime.now().isAfter(expiresAt!);

  Map<String, dynamic> toJson() => {
        'collection': collection,
        'itemId': itemId,
        'reference': reference,
        if (paymentId != null) 'paymentId': paymentId,
        if (expiresAt != null) 'expiresAt': expiresAt!.toIso8601String(),
      };

  factory PendingPaystackPayment.fromJson(Map<String, dynamic> json) {
    return PendingPaystackPayment(
      collection: json['collection'] as String? ?? '',
      itemId: json['itemId'] as String? ?? '',
      reference: json['reference'] as String? ?? '',
      paymentId: json['paymentId'] as String?,
      expiresAt: json['expiresAt'] is String
          ? DateTime.tryParse(json['expiresAt'] as String)
          : null,
    );
  }
}

/// Stockage local des références Paystack en attente de confirmation.
class PendingPaystackStore {
  static const String _keyPrefix = 'pending_paystack_ref_';

  static String _key(String collection, String itemId) =>
      '$_keyPrefix${collection}_$itemId';

  static Future<void> savePending({
    required String collection,
    required String itemId,
    required String reference,
    String? paymentId,
    DateTime? expiresAt,
  }) async {
    if (reference.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final record = PendingPaystackPayment(
      collection: collection,
      itemId: itemId,
      reference: reference,
      paymentId: paymentId,
      expiresAt: expiresAt,
    );
    await prefs.setString(_key(collection, itemId), jsonEncode(record.toJson()));
  }

  static Future<PendingPaystackPayment?> getPending({
    required String collection,
    required String itemId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(collection, itemId));
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw);
      if (map is Map<String, dynamic>) {
        final item = PendingPaystackPayment.fromJson(map);
        return item.reference.isNotEmpty ? item : null;
      }
    } catch (_) {}
    return null;
  }

  static Future<void> clearPending({
    required String collection,
    required String itemId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(collection, itemId));
  }
}
