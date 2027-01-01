/// Remembers what was just alerted, so a push and the 30-second refresh do
/// not both ring for the same thing. Kept per order *and* type: an offer that
/// rang must not silence "ready" or "cancelled" for the same order.
class AlertLog {
  AlertLog({this.window = const Duration(minutes: 2)});

  /// Long enough to cover the refresh that follows a push, short enough that
  /// an order offered again later rings again.
  final Duration window;
  final Map<String, DateTime> _seen = {};

  /// True when this alert is new and should ring.
  bool claim(String type, String orderId, {DateTime? now}) {
    final at = now ?? DateTime.now();
    _seen.removeWhere((_, seen) => at.difference(seen) >= window);
    final key = '$type:$orderId';
    if (_seen.containsKey(key)) return false;
    _seen[key] = at;
    return true;
  }
}
