import 'package:freezed_annotation/freezed_annotation.dart';
part 'payment_intent_body.freezed.dart';
part 'payment_intent_body.g.dart';

@freezed
class PaymentIntentBody with _$PaymentIntentBody {
  const factory PaymentIntentBody({
    @Default('') String collection,
    @Default('') String itemId,
    @Default('') String paymentMethod,
    @JsonKey(includeIfNull: false) String? paymentCredentials,
    @JsonKey(includeIfNull: false) String? otp,
    @JsonKey(includeIfNull: false) String? promoCode,
  }) = _PaymentIntentBody;

  factory PaymentIntentBody.fromJson(Map<String, dynamic> json) =>
      _$PaymentIntentBodyFromJson(json);
}
