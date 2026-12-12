import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immoplus/app/core/config/injection.dart';
import 'package:immoplus/app/features/hotel/pages/hotel_stay_action_page.dart';

void main() {
  setUp(() {
    getIt.registerSingleton<Dio>(Dio());
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('closes the hotel request sheet after a text field has focus',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(builder: (context) {
          return TextButton(
            onPressed: () => showModalBottomSheet<bool>(
              context: context,
              isScrollControlled: true,
              enableDrag: false,
              isDismissible: false,
              builder: (_) => const FractionallySizedBox(
                heightFactor: 0.88,
                child: HotelStayActionPage(
                  hotelId: 'hotel-1',
                  reservationId: 'res-1',
                  action: HotelStayAction.newRequest,
                  asSheet: true,
                ),
              ),
            ),
            child: const Text('Ouvrir'),
          );
        }),
      ),
    ));

    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).first);
    await tester.enterText(find.byType(TextField).first, 'Petit déjeuner');
    await tester.tap(find.byTooltip('Fermer'));
    await tester.pumpAndSettle();

    expect(find.byType(HotelStayActionPage), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
