// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'payment_itent_data.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$PaymentItentDataImpl _$$PaymentItentDataImplFromJson(
        Map<String, dynamic> json) =>
    _$PaymentItentDataImpl(
      id: json['id'] as String? ?? '',
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      amountNoFees: (json['amountNoFees'] as num?)?.toInt() ?? 0,
      paymentType: json['paymentType'] as String? ?? '',
      collection: json['collection'] as String? ?? '',
      paymentStatus: json['paymentStatus'] as String? ?? '',
      paymentMethod: json['paymentMethod'] as String? ?? '',
      itemId: json['itemId'] as String? ?? '',
      hub2PaymentId: json['hub2PaymentId'] as String? ?? '',
      hub2Exception: json['hub2Exception'] as String?,
      hub2NextAction: hub2NextActionFromJson(json['hub2NextAction']),
      hub2Token: json['hub2Token'] as String? ?? '',
      stripePaymentIntentId: json['stripePaymentIntentId'] as String?,
      stripeClientSecret: json['stripeClientSecret'] as String?,
      currency: json['currency'] as String?,
      paymentProvider: json['paymentProvider'] as String?,
      paystackReference: json['paystackReference'] as String?,
      paystackAuthorizationUrl: json['paystackAuthorizationUrl'] as String?,
      paystackAccessCode: json['paystackAccessCode'] as String?,
      paystackStatus: json['paystackStatus'] as String?,
      paidAt: json['paidAt'] == null
          ? null
          : DateTime.tryParse(json['paidAt'] as String),
      expiresAt: json['expiresAt'] == null
          ? null
          : DateTime.tryParse(json['expiresAt'] as String),
      amountBeforeDiscount: (json['amountBeforeDiscount'] as num?)?.toInt(),
      discountRate: json['discountRate'] as num?,
      discountAmount: (json['discountAmount'] as num?)?.toInt(),
      amountDue: (json['amountDue'] as num?)?.toInt(),
      promoCode: json['promoCode'] as String?,
      createdAt: json['createdAt'] == null
          ? null
          : DateTime.tryParse(json['createdAt'] as String),
      updatedAt: json['updatedAt'] == null
          ? null
          : DateTime.tryParse(json['updatedAt'] as String),
      deletedAt: json['deletedAt'] == null
          ? null
          : DateTime.tryParse(json['deletedAt'] as String),
    );

Map<String, dynamic> _$$PaymentItentDataImplToJson(
        _$PaymentItentDataImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'amount': instance.amount,
      'amountNoFees': instance.amountNoFees,
      'paymentType': instance.paymentType,
      'collection': instance.collection,
      'paymentStatus': instance.paymentStatus,
      'paymentMethod': instance.paymentMethod,
      'itemId': instance.itemId,
      'hub2PaymentId': instance.hub2PaymentId,
      'hub2Exception': instance.hub2Exception,
      'hub2NextAction': instance.hub2NextAction,
      'hub2Token': instance.hub2Token,
      'stripePaymentIntentId': instance.stripePaymentIntentId,
      'stripeClientSecret': instance.stripeClientSecret,
      'currency': instance.currency,
      'paymentProvider': instance.paymentProvider,
      'paystackReference': instance.paystackReference,
      'paystackAuthorizationUrl': instance.paystackAuthorizationUrl,
      'paystackAccessCode': instance.paystackAccessCode,
      'paystackStatus': instance.paystackStatus,
      'paidAt': instance.paidAt?.toIso8601String(),
      'expiresAt': instance.expiresAt?.toIso8601String(),
      'amountBeforeDiscount': instance.amountBeforeDiscount,
      'discountRate': instance.discountRate,
      'discountAmount': instance.discountAmount,
      'amountDue': instance.amountDue,
      'promoCode': instance.promoCode,
      'createdAt': instance.createdAt?.toIso8601String(),
      'updatedAt': instance.updatedAt?.toIso8601String(),
      'deletedAt': instance.deletedAt?.toIso8601String(),
    };
