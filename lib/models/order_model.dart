import '../utils/money.dart';

/// Order status as the API reports it:
/// pending → accepted → preparing → ready → picked_up → delivered, or rejected
/// or cancelled. A rider can hold an order while it is still pending.
enum OrderStatus {
  pending,
  accepted,
  preparing,
  ready,
  pickedUp,
  delivered,
  rejected,
  cancelled,
  unknown;

  static OrderStatus fromApi(String? s) => switch (s) {
    'pending' => pending,
    'accepted' => accepted,
    'preparing' => preparing,
    'ready' => ready,
    'picked_up' => pickedUp,
    'delivered' => delivered,
    'rejected' => rejected,
    'cancelled' => cancelled,
    _ => unknown,
  };
}

DateTime? _date(dynamic v) =>
    v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

double _double(dynamic v) => v is num ? v.toDouble() : 0;

int _int(dynamic v) => v is num ? v.toInt() : 0;

double? _doubleOrNull(dynamic v) =>
    v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);

/// Options may arrive as plain strings or as objects ({name, ...}).
String _optionLabel(dynamic e) {
  if (e is Map) {
    final name = e['name'] ?? e['label'] ?? e['value'];
    final group = e['group'] ?? e['group_name'];
    if (name == null) return '';
    return group != null ? '$group: $name' : name.toString();
  }
  return e?.toString() ?? '';
}

class OrderItemModel {
  final String name;
  final int qty;
  final String? notes;
  final List<String> options;

  const OrderItemModel({
    required this.name,
    required this.qty,
    this.notes,
    this.options = const [],
  });

  factory OrderItemModel.fromJson(Map<String, dynamic> j) => OrderItemModel(
    name: j['name'] ?? '',
    qty: _int(j['quantity']),
    notes: j['notes'],
    options:
        (j['options'] as List?)
            ?.map(_optionLabel)
            .where((s) => s.isNotEmpty)
            .toList() ??
        [],
  );
}

/// Why a delivery could not be handed over, as POST /deliveries/{id}/failed
/// takes it.
enum FailReason {
  customerRefused('customer_refused', 'Customer refused the order'),
  customerUnreachable('customer_unreachable', 'Customer could not be reached'),
  wrongAddress('wrong_address', 'Address wrong or not found'),
  other('other', 'Something else');

  const FailReason(this.api, this.label);
  final String api;
  final String label;

  /// The server needs a note to go with "other".
  bool get needsNote => this == other;
}

/// The reason an order ended early, in words.
String? cancellationLabel(String? reason) => switch (reason) {
  null || '' || 'other' => null,
  'out_of_stock' => 'Items out of stock',
  'too_busy' => 'Kitchen too busy',
  'closing_soon' => 'Restaurant closing soon',
  'cannot_deliver_there' => 'Outside delivery area',
  'technical_issue' => 'Technical issue',
  'customer_request' => 'Customer asked to cancel',
  'no_rider' => 'No rider available',
  'no_response' => 'Restaurant did not respond',
  'customer_refused' => 'Customer refused the order',
  'customer_unreachable' => 'Customer could not be reached',
  'wrong_address' => 'Address wrong or not found',
  _ => null,
};

/// Which actions the server currently allows on this delivery.
class OrderActions {
  final bool accept;
  final bool decline;
  final bool pickUp;
  final bool deliver;
  final bool fail;

  const OrderActions({
    this.accept = false,
    this.decline = false,
    this.pickUp = false,
    this.deliver = false,
    this.fail = false,
  });

  factory OrderActions.fromJson(Map<String, dynamic>? j) => OrderActions(
    accept: j?['accept'] == true,
    decline: j?['decline'] == true,
    pickUp: j?['pick_up'] == true,
    deliver: j?['deliver'] == true,
    fail: j?['fail'] == true,
  );
}

/// A delivery: an order this rider holds (taken from an offer, or assigned).
/// Money fields are rupees, as decimals (see utils/money.dart).
class OrderModel {
  final String id;
  final String code;
  final OrderStatus status;
  final String statusLabel;
  final bool isFinal;

  final String restaurantName;
  final String restaurantAddress;
  final String restaurantPhone;
  final double restaurantLat;
  final double restaurantLng;

  final String customerName;
  final String customerPhone;
  final String deliveryAddress;
  final double deliveryLat;
  final double deliveryLng;
  final String? deliveryNotes;

  final String currency;
  final String paymentMethod;
  final String paymentStatus;

  /// 0 when the order is already paid. Never fall back to [total].
  final double cashToCollect;
  final double total;
  final double deliveryFee;

  /// Read from the server, never worked out: each restaurant sets its own
  /// rider terms.
  final double riderFee;
  final int itemCount;

  final DateTime? scheduledFor;
  final DateTime? promisedAt;
  final DateTime? readyAt;
  final DateTime? assignedAt;
  final DateTime? acceptedAt;
  final DateTime? pickedUpAt;
  final DateTime? deliveredAt;
  final DateTime? cancelledAt;

  /// Picked up but never handed over. Its status is `cancelled`.
  final bool deliveryFailed;
  final String? cancellationReason;
  final String? cancellationNote;

  final OrderActions can;
  final List<OrderItemModel> items;

  const OrderModel({
    required this.id,
    required this.code,
    required this.status,
    required this.statusLabel,
    required this.isFinal,
    required this.restaurantName,
    required this.restaurantAddress,
    required this.restaurantPhone,
    required this.restaurantLat,
    required this.restaurantLng,
    required this.customerName,
    required this.customerPhone,
    required this.deliveryAddress,
    required this.deliveryLat,
    required this.deliveryLng,
    this.deliveryNotes,
    required this.currency,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.cashToCollect,
    required this.total,
    required this.deliveryFee,
    required this.riderFee,
    required this.itemCount,
    this.scheduledFor,
    this.promisedAt,
    this.readyAt,
    this.assignedAt,
    this.acceptedAt,
    this.pickedUpAt,
    this.deliveredAt,
    this.cancelledAt,
    this.deliveryFailed = false,
    this.cancellationReason,
    this.cancellationNote,
    required this.can,
    required this.items,
  });

  factory OrderModel.fromJson(Map<String, dynamic> j) {
    final pickup = (j['pickup'] as Map?)?.cast<String, dynamic>() ?? {};
    final dropoff = (j['dropoff'] as Map?)?.cast<String, dynamic>() ?? {};
    return OrderModel(
      id: j['id'].toString(),
      code: j['code'] ?? '',
      status: OrderStatus.fromApi(j['status']),
      statusLabel: j['status_label'] ?? '',
      isFinal: j['is_final'] == true,
      restaurantName: pickup['name'] ?? '',
      restaurantAddress: pickup['address'] ?? '',
      restaurantPhone: pickup['phone'] ?? '',
      restaurantLat: _double(pickup['latitude']),
      restaurantLng: _double(pickup['longitude']),
      customerName: dropoff['name'] ?? '',
      customerPhone: dropoff['phone'] ?? '',
      deliveryAddress: dropoff['address'] ?? '',
      deliveryLat: _double(dropoff['latitude']),
      deliveryLng: _double(dropoff['longitude']),
      deliveryNotes: dropoff['notes'],
      currency: j['currency_code'] ?? j['currency'] ?? 'PKR',
      paymentMethod: j['payment_method'] ?? '',
      paymentStatus: j['payment_status'] ?? '',
      cashToCollect: parseMoney(j['cash_to_collect']),
      total: parseMoney(j['total']),
      deliveryFee: parseMoney(j['delivery_fee']),
      riderFee: parseMoney(j['rider_fee']),
      itemCount: _int(j['item_count']),
      scheduledFor: _date(j['scheduled_for']),
      promisedAt: _date(j['promised_at']),
      readyAt: _date(j['ready_at']),
      assignedAt: _date(j['assigned_at']),
      acceptedAt: _date(j['accepted_at']),
      pickedUpAt: _date(j['picked_up_at']),
      deliveredAt: _date(j['delivered_at']),
      cancelledAt: _date(j['cancelled_at']),
      deliveryFailed: j['delivery_failed'] == true,
      cancellationReason: j['cancellation_reason'],
      cancellationNote: j['cancellation_note'],
      can: OrderActions.fromJson((j['can'] as Map?)?.cast<String, dynamic>()),
      items:
          (j['items'] as List?)
              ?.map(
                (e) =>
                    OrderItemModel.fromJson((e as Map).cast<String, dynamic>()),
              )
              .toList() ??
          [],
    );
  }

  /// Assigned by staff but the rider hasn't accepted or picked it up yet.
  bool get awaitingResponse =>
      !isFinal && acceptedAt == null && status != OrderStatus.pickedUp;

  /// Accepted (or picked up) and still in progress.
  bool get inProgress => !isFinal && !awaitingResponse;

  bool get isCashToCollect => cashToCollect > 0;

  String get paymentLabel => switch (paymentMethod) {
    'cash' => 'Cash on delivery',
    'card' => 'Card (paid)',
    '' => 'Unknown',
    _ => paymentMethod[0].toUpperCase() + paymentMethod.substring(1),
  };

  DateTime get sortTime => assignedAt ?? promisedAt ?? DateTime(2000);
}

/// An order offered to every free rider in the city as soon as it is placed
/// (GET /rider/offers), often before the restaurant has answered. It has no
/// deadline: it stays until someone takes it or the order ends. The first rider to accept takes it; the
/// rest get a refusal. Customer name and phone are withheld until accepted.
class OfferModel {
  /// The order id; /offers/{id}/accept and /skip take it.
  final String id;
  final OrderModel order;

  /// Null until the rider has sent a location.
  final double? toPickupKm;
  final double? deliveryKm;

  const OfferModel({
    required this.id,
    required this.order,
    this.toPickupKm,
    this.deliveryKm,
  });

  factory OfferModel.fromJson(Map<String, dynamic> j) {
    // The order is the offer itself; tolerate an older nested shape.
    final nested = j['delivery'] ?? j['order'];
    final orderJson = nested is Map
        ? nested.cast<String, dynamic>()
        : Map<String, dynamic>.of(j);
    return OfferModel(
      id: j['id'].toString(),
      order: OrderModel.fromJson(orderJson),
      toPickupKm: _doubleOrNull(j['to_pickup_km']),
      deliveryKm: _doubleOrNull(j['delivery_km']),
    );
  }
}
