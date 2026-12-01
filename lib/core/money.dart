import 'package:intl/intl.dart';

// Peru writes money as "S/ 1,234.50" (symbol first, point for decimals). intl's es_PE
// currency pattern gives "1234,50 S/", so the format is spelled out here.
final _amount = NumberFormat('#,##0.00', 'en_US');

/// 420 -> "S/ 4.20". All money in the app is stored as céntimos.
String soles(int cents) => '${cents < 0 ? '-' : ''}S/ ${_amount.format(cents.abs() / 100)}';

/// "4.2", "4,20" or "S/ 4.20" -> 420. Returns null if it isn't a valid amount.
int? parseCents(String input) {
  final clean = input.replaceAll(RegExp(r'[^0-9.,]'), '').replaceAll(',', '.');
  if (clean.isEmpty || RegExp(r'\..*\.').hasMatch(clean)) return null;
  final value = double.tryParse(clean);
  if (value == null || value < 0) return null;
  return (value * 100).round();
}

/// 420 -> "4.20", for prefilling text fields.
String centsToInput(int cents) => (cents / 100).toStringAsFixed(2);
