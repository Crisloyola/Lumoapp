import 'db.dart';

/// Days of sales used to measure how fast each product sells.
const forecastWindowDays = 14;

/// A product is flagged when it will run out within this many days. Kept under a
/// week so "el jueves" can only mean the coming Thursday.
const forecastHorizonDays = 6;

const _weekdays = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];

DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);

/// Calendar days from [today] to [day] (0 = today). UTC avoids DST surprises.
int daysUntil(DateTime day, DateTime today) => _day(day).difference(_day(today)).inDays;

/// The day the product runs out at the pace of the last [windowDays] days.
/// Today if it is already out; null if it hasn't sold, so there's no pace to go by.
DateTime? runOutDay({
  required int stock,
  required int unitsSold,
  required DateTime today,
  int windowDays = forecastWindowDays,
}) {
  if (stock <= 0) return DateTime(today.year, today.month, today.day);
  if (unitsSold <= 0) return null;
  final days = (stock * windowDays / unitsSold).floor();
  return DateTime(today.year, today.month, today.day + days);
}

/// "hoy", "mañana", "el jueves" or "en 12 días".
String runOutLabel(DateTime day, DateTime today) {
  final d = daysUntil(day, today);
  if (d <= 0) return 'hoy';
  if (d == 1) return 'mañana';
  if (d < 7) return 'el ${_weekdays[day.weekday - 1]}';
  return 'en $d días';
}

/// A product to restock: low (at or under its minimum) or running out soon.
class StockAlert {
  const StockAlert(this.product, this.runOut);
  final Product product;

  /// When it runs out at the current pace; null if it isn't selling.
  final DateTime? runOut;

  bool get isOut => product.stock <= 0;

  /// "Arroz 1 kg se agotó." / "Arroz 1 kg: quedan 4, se agota el jueves." / "Arroz 1 kg: quedan 4."
  String text(DateTime today) {
    final p = product;
    if (isOut) return '${p.name} se agotó.';
    final units = '${p.stock} ${p.stock == 1 ? 'unidad' : 'unidades'}';
    if (runOut == null) return '${p.name}: quedan $units.';
    return '${p.name}: quedan $units, se agota ${runOutLabel(runOut!, today)}.';
  }
}

/// Run-out day for one product, but only when it falls inside the horizon.
DateTime? soonRunOut(Product p, int unitsSold, DateTime today) {
  final day = runOutDay(stock: p.stock, unitsSold: unitsSold, today: today);
  return day != null && daysUntil(day, today) <= forecastHorizonDays ? day : null;
}

/// Products to restock, most urgent first: out of stock, then by run-out day,
/// then those under their minimum that aren't selling.
List<StockAlert> stockAlerts(List<Product> products, Map<String, int> unitsSold, DateTime today) {
  final alerts = <StockAlert>[
    for (final p in products)
      if (p.deletedAt == null)
        if (soonRunOut(p, unitsSold[p.id] ?? 0, today) case final runOut?)
          StockAlert(p, runOut)
        else if (p.stock <= p.minStock)
          StockAlert(p, runOutDay(stock: p.stock, unitsSold: unitsSold[p.id] ?? 0, today: today)),
  ];
  alerts.sort((a, b) {
    if (a.isOut != b.isOut) return a.isOut ? -1 : 1;
    final ra = a.runOut, rb = b.runOut;
    if (ra != null && rb != null && ra != rb) return ra.compareTo(rb);
    if ((ra == null) != (rb == null)) return ra == null ? 1 : -1;
    return a.product.stock.compareTo(b.product.stock);
  });
  return alerts;
}
