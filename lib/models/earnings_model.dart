import '../utils/money.dart';

int _int(dynamic v) => v is num ? v.toInt() : 0;

class EarningsPeriod {
  /// Delivered orders. A failed delivery that was still paid adds to
  /// [earned] but is not counted here.
  final int deliveries;
  final double earned;
  final double cashCollected;

  const EarningsPeriod({
    this.deliveries = 0,
    this.earned = 0,
    this.cashCollected = 0,
  });

  factory EarningsPeriod.fromJson(dynamic j) => j is Map
      ? EarningsPeriod(
          deliveries: _int(j['deliveries']),
          earned: parseMoney(j['earned']),
          cashCollected: parseMoney(j['cash_collected']),
        )
      : const EarningsPeriod();
}

/// GET /rider/earnings. Every figure is the server's own.
class EarningsModel {
  final EarningsPeriod period;
  final EarningsPeriod today;
  final EarningsPeriod thisWeek;

  /// Cash collected and not handed over yet: the rider owes it to Hungeri.
  final double cashInHand;

  /// Earned and not paid out yet: Hungeri owes it to the rider.
  final double earningsDue;

  /// Above zero the rider owes Hungeri; below zero Hungeri owes the rider.
  final double net;

  const EarningsModel({
    required this.period,
    required this.today,
    required this.thisWeek,
    required this.cashInHand,
    required this.earningsDue,
    required this.net,
  });

  factory EarningsModel.fromJson(Map<String, dynamic> j) {
    final balance = j['balance'] is Map ? j['balance'] as Map : const {};
    return EarningsModel(
      period: EarningsPeriod.fromJson(j['period']),
      today: EarningsPeriod.fromJson(j['today']),
      thisWeek: EarningsPeriod.fromJson(j['this_week']),
      cashInHand: parseMoney(balance['cash_in_hand']),
      earningsDue: parseMoney(balance['earnings_due']),
      net: parseMoney(balance['net']),
    );
  }
}

/// One handover of cash, or one payout, as staff recorded it.
class SettlementModel {
  final String id;
  final String label;

  /// True for a payout to the rider, false for cash they handed over.
  final bool isPayout;
  final double amount;
  final String? note;
  final DateTime? createdAt;

  const SettlementModel({
    required this.id,
    required this.label,
    required this.isPayout,
    required this.amount,
    this.note,
    this.createdAt,
  });

  factory SettlementModel.fromJson(Map<String, dynamic> j) => SettlementModel(
    id: j['id'].toString(),
    label: j['type_label'] ?? '',
    isPayout: j['type'] == 'payout',
    amount: parseMoney(j['amount']),
    note: j['note'],
    createdAt: DateTime.tryParse(j['created_at']?.toString() ?? '')?.toLocal(),
  );
}

/// Where a paginated list has got to (Laravel's `meta`).
class PageInfo {
  final int page;
  final bool hasMore;
  const PageInfo({this.page = 1, this.hasMore = false});

  factory PageInfo.fromJson(dynamic meta) => meta is Map
      ? PageInfo(
          page: _int(meta['current_page']),
          hasMore: _int(meta['current_page']) < _int(meta['last_page']),
        )
      : const PageInfo();
}
