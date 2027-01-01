import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hungeri_rider_app/models/order_model.dart';
import 'package:hungeri_rider_app/services/alert_log.dart';
import 'package:hungeri_rider_app/utils/order_status_ui.dart';
import 'package:hungeri_rider_app/widgets/fail_delivery_sheet.dart';

OrderModel _order(Map<String, dynamic> j) => OrderModel.fromJson({
  'id': '01K',
  'code': 'HG-1',
  'accepted_at': '2027-01-01T10:00:00+00:00',
  ...j,
});

void main() {
  test('an order taken before the restaurant answered is not "preparing"', () {
    expect(orderStatusUi(_order({'status': 'pending'})).chip, 'Not confirmed');
  });

  test('a rejected order says do not pick it up', () {
    final ui = orderStatusUi(_order({'status': 'rejected', 'is_final': true}));
    expect(ui.chip, 'Rejected');
    expect(ui.banner, contains('do not pick it up'));
  });

  test('a failed delivery is told apart from a cancelled order', () {
    final order = _order({
      'status': 'cancelled',
      'is_final': true,
      'delivery_failed': true,
      'cancellation_reason': 'customer_refused',
      'can': {'fail': false},
    });
    expect(orderStatusUi(order).chip, 'Not delivered');
    expect(
      cancellationLabel(order.cancellationReason),
      'Customer refused the order',
    );
  });

  test('reads can.fail', () {
    expect(_order({'status': 'picked_up'}).can.fail, isFalse);
    expect(
      _order({
        'status': 'picked_up',
        'can': {'fail': true},
      }).can.fail,
      isTrue,
    );
  });

  test('an offer that rang does not silence later news on the order', () {
    final log = AlertLog();
    final t = DateTime(2027);
    expect(log.claim('delivery_offer', 'a', now: t), isTrue);
    expect(log.claim('delivery_offer', 'a', now: t), isFalse);
    expect(log.claim('delivery_ready', 'a', now: t), isTrue);
    expect(log.claim('delivery_cancelled', 'a', now: t), isTrue);
    // Offered again later, after a hand-back.
    final later = t.add(const Duration(minutes: 3));
    expect(log.claim('delivery_offer', 'a', now: later), isTrue);
  });

  testWidgets('"Something else" cannot be sent without a note', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    FailReason? sent;
    String? note;
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
          home: Scaffold(
            body: FailDeliverySheet(
              code: 'HG-1',
              onSubmit: (r, n) async {
                sent = r;
                note = n;
                return true;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Something else'));
    await tester.pump();
    await tester.tap(find.text('Close order'));
    await tester.pump();
    expect(sent, isNull);

    await tester.enterText(find.byType(TextField), 'Road closed');
    await tester.pump();
    await tester.tap(find.text('Close order'));
    await tester.pumpAndSettle();
    expect(sent, FailReason.other);
    expect(note, 'Road closed');
  });
}
