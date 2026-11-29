/// API money is rupees and is used exactly as it arrives: never converted
/// to paisa, never rounded. JSON drops a trailing .0 (1070.0 arrives as
/// 1070), so it is always held as a double. Percentages (commission_rate,
/// tax_percent) are not money.
double parseMoney(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? 0;
  return 0;
}

/// The amount as the API gave it, as a double, with thousands separators:
/// "Rs 1,070.0", "Rs 143.94". The decimals are left exactly as they are.
String formatMoney(num rupees) {
  final text = rupees.toDouble().toString();
  final negative = text.startsWith('-');
  final digits = negative ? text.substring(1) : text;
  final dot = digits.indexOf('.');
  final whole = dot == -1 ? digits : digits.substring(0, dot);
  final fraction = dot == -1 ? '' : digits.substring(dot);
  final grouped = whole.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return 'Rs ${negative ? '-' : ''}$grouped$fraction';
}

/// For count-up animations: whole steps while moving, the exact amount at
/// the end.
String formatMoneyAnimated(double v, double end) =>
    formatMoney(v == end ? end : v.roundToDouble());
