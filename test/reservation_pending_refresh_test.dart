import 'package:flutter_test/flutter_test.dart';
import 'package:immoplus/app/features/fast-track-book/reservation_pending_smart.dart';

void main() {
  test('one payment confirmation emits one local refresh', () {
    final before = ReservationPendingBanner.refreshNotifier.value;

    ReservationPendingBanner.onPaymentConfirmed('payment-refresh-test-1');
    ReservationPendingBanner.onPaymentConfirmed('payment-refresh-test-1');
    expect(ReservationPendingBanner.refreshNotifier.value, before + 1);

    ReservationPendingBanner.onPaymentConfirmed('payment-refresh-test-2');
    expect(ReservationPendingBanner.refreshNotifier.value, before + 2);
  });
}
