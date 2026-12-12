import 'dart:convert';

import 'package:freezed_annotation/freezed_annotation.dart';

import 'next_action_model.dart';

part 'payment_itent_data.freezed.dart';
part 'payment_itent_data.g.dart';

/// Certains endpoints (ex: `paystack_card`) renvoient `hub2NextAction` sous
/// forme de chaîne JSON sérialisée plutôt que d'objet Map. Ce parseur tolère
/// les deux formats sans jamais lever de TypeError.
Hub2NextAction? hub2NextActionFromJson(dynamic raw) {
  if (raw == null) return null;
  if (raw is Map<String, dynamic>) {
    return Hub2NextAction.fromJson(raw);
  }
  if (raw is Map) {
    return Hub2NextAction.fromJson(Map<String, dynamic>.from(raw));
  }
  if (raw is String && raw.trim().isNotEmpty) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return Hub2NextAction.fromJson(decoded);
      }
      if (decoded is Map) {
        return Hub2NextAction.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
  }
  return null;
}

@freezed
class PaymentItentData with _$PaymentItentData {
  factory PaymentItentData({
    @Default('') String id,
    @Default(0) int amount,
    @Default(0) int amountNoFees,
    @Default('') String paymentType,
    @Default('') String collection,
    @Default('') String paymentStatus,
    @Default('') String paymentMethod,
    @Default('') String itemId,
    @Default('') String hub2PaymentId,
    String? hub2Exception,
    @JsonKey(fromJson: hub2NextActionFromJson) Hub2NextAction? hub2NextAction,
    @Default('') String hub2Token,
    //Hub2Metadata? hub2Metadata,
    String? stripePaymentIntentId,
    String? stripeClientSecret,
    String? currency,
    String? paymentProvider,
    String? paystackReference,
    String? paystackAuthorizationUrl,
    String? paystackAccessCode,
    String? paystackStatus,
    DateTime? paidAt,
    DateTime? expiresAt,
    int? amountBeforeDiscount,
    num? discountRate,
    int? discountAmount,
    int? amountDue,
    String? promoCode,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
    //@Default('') String customerId,
    //UserModel? customer,
  }) = _PaymentItentData;

  factory PaymentItentData.fromJson(Map<String, dynamic> json) =>
      _$PaymentItentDataFromJson(json);
}
