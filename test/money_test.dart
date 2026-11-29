import 'package:flutter_test/flutter_test.dart';
import 'package:hungeri_rider_app/models/order_model.dart';
import 'package:hungeri_rider_app/utils/money.dart';

void main() {
  test('money is rupees, parsed as a decimal', () {
    expect(parseMoney(3224), 3224.0);
    expect(parseMoney(143.94), 143.94);
    expect(parseMoney('1560'), 1560.0);
    expect(parseMoney(null), 0);
  });

  test('shows the amount as it came, never converted to paisa', () {
    expect(formatMoney(1070), 'Rs 1,070.0');
    expect(formatMoney(1070.0), 'Rs 1,070.0');
    expect(formatMoney(3224), 'Rs 3,224.0');
    expect(formatMoney(143.94), 'Rs 143.94');
    expect(formatMoney(0), 'Rs 0.0');
    expect(formatMoney(999), 'Rs 999.0');
    expect(formatMoney(1234567.5), 'Rs 1,234,567.5');
    expect(formatMoney(-1070), 'Rs -1,070.0');
  });

  test('parses the offer from the Nov 2026 order-journey doc', () {
    final offer = OfferModel.fromJson({
      'id': '01M7ZQBRFHRDMT9633W3Z4A0CX',
      'code': 'HG-RX995U',
      'status': 'accepted',
      'status_label': 'Accepted',
      'pickup': {
        'restaurant_id': '01M7ZQBR7RZ86QYJ87R9E72X5C',
        'name': 'Pizza Hub',
        'address': '39110 Christelle Dale Suite 593, Satellite Town, Sargodha',
        'latitude': 32.0836,
        'longitude': 72.6711,
      },
      'dropoff': {
        'address': 'House 14, Street 3, Satellite Town, Sargodha',
        'latitude': 32.079,
        'longitude': 72.6752,
      },
      'to_pickup_km': null,
      'delivery_km': 0.6,
      'currency': 'PKR',
      'payment_method': 'cash',
      'cash_to_collect': 3224,
      'rider_fee': 150,
      'item_count': 2,
      'scheduled_for': null,
      'promised_at': '2026-11-21T19:19:38+00:00',
      'offer_ends_at': '2026-11-21T19:04:38+00:00',
    });
    expect(offer.id, '01M7ZQBRFHRDMT9633W3Z4A0CX');
    expect(offer.order.restaurantName, 'Pizza Hub');
    expect(offer.order.cashToCollect, 3224);
    expect(offer.order.riderFee, 150);
    expect(offer.order.itemCount, 2);
    expect(offer.toPickupKm, isNull);
    expect(offer.deliveryKm, 0.6);
    expect(offer.endsAt, DateTime.utc(2026, 11, 21, 19, 4, 38).toLocal());
    expect(offer.isExpired, isTrue);
  });

  test('parses item options given as strings or objects', () {
    final item = OrderItemModel.fromJson({
      'name': 'Pizza',
      'quantity': 2,
      'options': ['Extra cheese', {'name': 'Large', 'group': 'Size'}],
    });
    expect(item.options, ['Extra cheese', 'Size: Large']);
  });
}
