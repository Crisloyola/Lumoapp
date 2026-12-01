import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'db.dart';
import 'repository.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final repositoryProvider = Provider<LumoRepository>(
  (ref) => LumoRepository(ref.watch(databaseProvider)),
);

final productsProvider = StreamProvider<List<Product>>(
  (ref) => ref.watch(repositoryProvider).watchProducts(),
);
final lowStockProvider = StreamProvider<List<Product>>(
  (ref) => ref.watch(repositoryProvider).watchLowStock(),
);
final todayProvider = StreamProvider<TodaySummary>(
  (ref) => ref.watch(repositoryProvider).watchToday(),
);
final last7DaysProvider = StreamProvider<List<int>>(
  (ref) => ref.watch(repositoryProvider).watchLast7Days(),
);
final recentSalesProvider = StreamProvider<List<Sale>>(
  (ref) => ref.watch(repositoryProvider).watchRecentSales(),
);
final last7DaysSalesReportProvider = StreamProvider<SalesReport>(
  (ref) => ref.watch(repositoryProvider).watchLast7DaysReport(),
);
final customerBalancesProvider = StreamProvider<List<CustomerBalance>>(
  (ref) => ref.watch(repositoryProvider).watchCustomerBalances(),
);

/// The sale being built: product id -> quantity.
class CartNotifier extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() => const {};

  void add(Product p) {
    final quantity = state[p.id] ?? 0;
    if (p.stock <= 0 || quantity >= p.stock) return;
    state = {...state, p.id: quantity + 1};
  }

  void remove(Product p) {
    final q = (state[p.id] ?? 0) - 1;
    state = q <= 0 ? ({...state}..remove(p.id)) : {...state, p.id: q};
  }

  void clear() => state = const {};
}

final cartProvider = NotifierProvider<CartNotifier, Map<String, int>>(
  CartNotifier.new,
);

/// Cart lines resolved against the current product list.
final cartLinesProvider = Provider<List<CartLine>>((ref) {
  final cart = ref.watch(cartProvider);
  final products = ref.watch(productsProvider).value ?? const [];
  return [
    for (final p in products)
      if (cart[p.id] != null) CartLine(p, cart[p.id]!),
  ];
});
