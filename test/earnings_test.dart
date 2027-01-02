import 'package:flutter_test/flutter_test.dart';
import 'package:hungeri_rider_app/models/earnings_model.dart';

void main() {
  test('reads GET /rider/earnings', () {
    final e = EarningsModel.fromJson({
      'currency': 'PKR',
      'period': {'deliveries': 6, 'earned': 900, 'cash_collected': 7420},
      'today': {'deliveries': 6, 'earned': 900, 'cash_collected': 7420},
      'this_week': {'deliveries': 21, 'earned': 3150, 'cash_collected': 24100},
      'balance': {'cash_in_hand': 7500, 'earnings_due': 900, 'net': 6600},
    });
    expect(e.thisWeek.deliveries, 21);
    expect(e.thisWeek.cashCollected, 24100);
    expect(e.cashInHand, 7500);
    expect(e.net, 6600);
  });

  test('a payout is told apart from cash handed over', () {
    SettlementModel entry(String type) => SettlementModel.fromJson({
      'id': '1',
      'type': type,
      'type_label': 'x',
      'amount': 7500,
      'created_at': '2026-10-26T18:02:11+00:00',
    });
    expect(entry('payout').isPayout, isTrue);
    expect(entry('cash_handover').isPayout, isFalse);
  });

  test('knows when a list has older pages', () {
    expect(
      PageInfo.fromJson({'current_page': 1, 'last_page': 3}).hasMore,
      isTrue,
    );
    expect(
      PageInfo.fromJson({'current_page': 3, 'last_page': 3}).hasMore,
      isFalse,
    );
    expect(PageInfo.fromJson(null).hasMore, isFalse);
  });
}
