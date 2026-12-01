import 'package:drift/drift.dart';

import 'db.dart';

/// A customer with how much they currently owe (fiado minus payments).
class CustomerBalance {
  const CustomerBalance(this.customer, this.balanceCents);
  final Customer customer;
  final int balanceCents;
}

class TodaySummary {
  const TodaySummary({
    required this.totalCents,
    required this.profitCents,
    required this.count,
  });
  final int totalCents;
  final int profitCents;
  final int count;
}

/// One line of the cart, with the product as it was when added.
class CartLine {
  const CartLine(this.product, this.quantity);
  final Product product;
  final int quantity;
  int get subtotalCents => product.priceCents * quantity;
}

class LumoRepository {
  LumoRepository(this.db);
  final AppDatabase db;

  DateTime _startOfDay([DateTime? d]) {
    final n = d ?? DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  // ---------- Productos ----------

  Stream<List<Product>> watchProducts() {
    return (db.select(db.products)
          ..where((p) => p.deletedAt.isNull())
          ..orderBy([(p) => OrderingTerm.asc(p.name)]))
        .watch();
  }

  Stream<List<Product>> watchLowStock() {
    return (db.select(db.products)
          ..where(
            (p) => p.deletedAt.isNull() & p.stock.isSmallerOrEqual(p.minStock),
          )
          ..orderBy([(p) => OrderingTerm.asc(p.stock)]))
        .watch();
  }

  Future<void> saveProduct({
    String? id,
    required String name,
    required String category,
    required int priceCents,
    required int costCents,
    required int stock,
    required int minStock,
  }) async {
    final now = DateTime.now();
    final data = ProductsCompanion(
      name: Value(name),
      category: Value(category),
      priceCents: Value(priceCents),
      costCents: Value(costCents),
      stock: Value(stock),
      minStock: Value(minStock),
      updatedAt: Value(now),
      syncedAt: const Value(null),
    );
    if (id == null) {
      await db.into(db.products).insert(data);
    } else {
      await (db.update(db.products)..where((p) => p.id.equals(id))).write(data);
    }
  }

  Future<void> deleteProduct(String id) {
    final now = DateTime.now();
    return (db.update(db.products)..where((p) => p.id.equals(id))).write(
      ProductsCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
        syncedAt: const Value(null),
      ),
    );
  }

  /// Example catalogue so a new user can try the sale flow right away.
  Future<void> seedExampleProducts() async {
    const items = [
      ('Gaseosa 500 ml', 'Bebidas', 250, 200, 48),
      ('Agua 625 ml', 'Bebidas', 150, 100, 60),
      ('Arroz 1 kg', 'Abarrotes', 420, 360, 4),
      ('Aceite 1 L', 'Abarrotes', 990, 850, 0),
      ('Pan francés x6', 'Abarrotes', 120, 80, 30),
      ('Leche 1 L', 'Abarrotes', 450, 380, 12),
      ('Detergente 500 g', 'Limpieza', 550, 430, 15),
      ('Lejía 1 L', 'Limpieza', 320, 240, 7),
    ];
    await db.batch((b) {
      b.insertAll(db.products, [
        for (final (name, cat, price, cost, stock) in items)
          ProductsCompanion.insert(
            name: name,
            category: Value(cat),
            priceCents: price,
            costCents: Value(cost),
            stock: Value(stock),
          ),
      ]);
    });
  }

  /// Rows not yet uploaded to Supabase, across all tables.
  Future<int> countUnsynced() async {
    var n = 0;
    for (final t in [
      'products',
      'customers',
      'sales',
      'sale_items',
      'credit_payments',
    ]) {
      final row = await db
          .customSelect('SELECT COUNT(*) AS n FROM $t WHERE synced_at IS NULL')
          .getSingle();
      n += row.read<int>('n');
    }
    return n;
  }

  /// Deletes everything on this phone (used when signing out, so the next account
  /// doesn't see this one's data). Children first because of foreign keys.
  Future<void> wipeLocalData() {
    return db.transaction(() async {
      for (final TableInfo t in [
        db.saleItems,
        db.creditPayments,
        db.sales,
        db.customers,
        db.products,
      ]) {
        await db.delete(t).go();
      }
    });
  }

  // ---------- Ventas ----------

  /// Records the sale, its items and the stock movement in one transaction.
  Future<Sale> checkout(
    List<CartLine> lines,
    PayMethod method, {
    String? customerId,
  }) {
    assert(lines.isNotEmpty);
    assert(
      method != PayMethod.fiado || customerId != null,
      'Un fiado necesita cliente',
    );

    return db.transaction(() async {
      final maxNumber = db.sales.number.max();
      final last = await (db.selectOnly(
        db.sales,
      )..addColumns([maxNumber])).map((r) => r.read(maxNumber)).getSingle();

      final total = lines.fold<int>(0, (s, l) => s + l.subtotalCents);
      final profit = lines.fold<int>(
        0,
        (s, l) => s + (l.product.priceCents - l.product.costCents) * l.quantity,
      );

      final sale = await db
          .into(db.sales)
          .insertReturning(
            SalesCompanion.insert(
              number: (last ?? 0) + 1,
              totalCents: total,
              profitCents: profit,
              method: method,
              customerId: Value(customerId),
            ),
          );

      final now = DateTime.now();
      for (final l in lines) {
        await db
            .into(db.saleItems)
            .insert(
              SaleItemsCompanion.insert(
                saleId: sale.id,
                productId: l.product.id,
                productName: l.product.name,
                quantity: l.quantity,
                priceCents: l.product.priceCents,
                costCents: l.product.costCents,
              ),
            );
        await db.customUpdate(
          'UPDATE products SET stock = stock - ?, updated_at = ?, synced_at = NULL WHERE id = ?',
          variables: [
            Variable.withInt(l.quantity),
            Variable.withDateTime(now),
            Variable.withString(l.product.id),
          ],
          updates: {db.products},
        );
      }
      return sale;
    });
  }

  Stream<List<Sale>> watchRecentSales({int limit = 20}) {
    return (db.select(db.sales)
          ..where((s) => s.deletedAt.isNull())
          ..orderBy([(s) => OrderingTerm.desc(s.createdAt)])
          ..limit(limit))
        .watch();
  }

  Stream<TodaySummary> watchToday() {
    final start = _startOfDay();
    return (db.select(db.sales)..where(
          (s) => s.deletedAt.isNull() & s.createdAt.isBiggerOrEqualValue(start),
        ))
        .watch()
        .map(
          (sales) => TodaySummary(
            totalCents: sales.fold(0, (s, e) => s + e.totalCents),
            profitCents: sales.fold(0, (s, e) => s + e.profitCents),
            count: sales.length,
          ),
        );
  }

  /// Sales total for each of the last 7 days, oldest first.
  Stream<List<int>> watchLast7Days() {
    final start = _startOfDay().subtract(const Duration(days: 6));
    return (db.select(db.sales)..where(
          (s) => s.deletedAt.isNull() & s.createdAt.isBiggerOrEqualValue(start),
        ))
        .watch()
        .map((sales) {
          final totals = List.filled(7, 0);
          for (final s in sales) {
            final day = _startOfDay(s.createdAt).difference(start).inDays;
            if (day >= 0 && day < 7) totals[day] += s.totalCents;
          }
          return totals;
        });
  }

  Future<List<SaleItem>> saleItems(String saleId) {
    return (db.select(
      db.saleItems,
    )..where((i) => i.saleId.equals(saleId) & i.deletedAt.isNull())).get();
  }

  Future<Customer?> customerById(String customerId) {
    return (db.select(
      db.customers,
    )..where((c) => c.id.equals(customerId))).getSingleOrNull();
  }

  /// Sales made since the 1st of this month (the Gratis plan includes 300).
  Stream<int> watchSalesThisMonth() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month);
    final count = db.sales.id.count();
    return (db.selectOnly(db.sales)
          ..addColumns([count])
          ..where(
            db.sales.deletedAt.isNull() &
                db.sales.createdAt.isBiggerOrEqualValue(start),
          ))
        .map((r) => r.read(count) ?? 0)
        .watchSingle();
  }

  // ---------- Lumo IA ----------

  /// Compact picture of the business for Lumo IA, built on the phone so it is
  /// current even when the last sync was hours ago. Money stays in céntimos.
  /// Customer phones are left out on purpose: the assistant doesn't need them.
  Future<Map<String, Object?>> aiSnapshot({DateTime? now}) async {
    final today = _startOfDay(now);
    final since28 = today.subtract(const Duration(days: 27));
    final since14 = today.subtract(const Duration(days: 13));
    const weekdays = [
      'lunes',
      'martes',
      'miércoles',
      'jueves',
      'viernes',
      'sábado',
      'domingo',
    ];

    final sales =
        await (db.select(db.sales)..where(
              (s) =>
                  s.deletedAt.isNull() &
                  s.createdAt.isBiggerOrEqualValue(since28),
            ))
            .get();
    final todaySales = sales
        .where((s) => !s.createdAt.isBefore(today))
        .toList();
    final byMethod = <String, int>{};
    for (final s in todaySales) {
      byMethod[s.method.name] = (byMethod[s.method.name] ?? 0) + s.totalCents;
    }
    final byWeekday = {for (final d in weekdays) d: 0};
    final last7 = List.filled(7, 0);
    final weekStart = today.subtract(const Duration(days: 6));
    for (final s in sales) {
      final d = weekdays[s.createdAt.weekday - 1];
      byWeekday[d] = byWeekday[d]! + s.totalCents;
      final i = _startOfDay(s.createdAt).difference(weekStart).inDays;
      if (i >= 0 && i < 7) last7[i] += s.totalCents;
    }

    final soldRows = await db
        .customSelect(
          'SELECT i.product_id AS id, SUM(i.quantity) AS units '
          'FROM sale_items i JOIN sales s ON s.id = i.sale_id '
          'WHERE s.deleted_at IS NULL AND i.deleted_at IS NULL AND s.created_at >= ? '
          'GROUP BY i.product_id',
          variables: [Variable.withDateTime(since14)],
          readsFrom: {db.saleItems, db.sales},
        )
        .get();
    final sold = {
      for (final r in soldRows) r.read<String>('id'): r.read<int>('units'),
    };

    final products = await (db.select(
      db.products,
    )..where((p) => p.deletedAt.isNull())).get();
    // Most at risk first, so the useful ones survive the cap.
    products.sort(
      (a, b) => (a.stock - a.minStock).compareTo(b.stock - b.minStock),
    );

    final debtors = (await watchCustomerBalances().first)
        .where((c) => c.balanceCents > 0)
        .toList();
    final lastRows = await db
        .customSelect(
          "SELECT customer_id AS id, MAX(created_at) AS last FROM sales "
          "WHERE method = 'fiado' AND deleted_at IS NULL AND customer_id IS NOT NULL GROUP BY customer_id",
          readsFrom: {db.sales},
        )
        .get();
    final lastFiado = {
      for (final r in lastRows) r.read<String>('id'): r.read<DateTime>('last'),
    };

    return {
      'hoy':
          '${weekdays[today.weekday - 1]} ${today.day}/${today.month}/${today.year}',
      'ventas_hoy': {
        'total_cents': todaySales.fold(0, (s, e) => s + e.totalCents),
        'ganancia_cents': todaySales.fold(0, (s, e) => s + e.profitCents),
        'cantidad': todaySales.length,
        'por_metodo_cents': byMethod,
      },
      'ventas_ultimos_7_dias_cents': last7,
      'ventas_28_dias_por_dia_de_semana_cents': byWeekday,
      'productos': [
        for (final p in products.take(150))
          {
            'nombre': p.name,
            'categoria': p.category,
            'stock': p.stock,
            'stock_minimo': p.minStock,
            'precio_cents': p.priceCents,
            'costo_cents': p.costCents,
            'vendidos_ultimos_14_dias': sold[p.id] ?? 0,
          },
      ],
      'fiados': [
        for (final c in debtors.take(50))
          {
            'cliente': c.customer.name,
            'debe_cents': c.balanceCents,
            if (lastFiado[c.customer.id] != null)
              'dias_desde_ultimo_fiado': today
                  .difference(_startOfDay(lastFiado[c.customer.id]))
                  .inDays,
          },
      ],
    };
  }

  /// One-line tip computed on the phone (no internet, no quota), shown on Inicio.
  Future<String?> localTip({DateTime? now}) async {
    final snap = await aiSnapshot(now: now);
    final products = (snap['productos'] as List).cast<Map<String, Object?>>();
    for (final p in products) {
      if ((p['stock'] as int) <= 0 &&
          (p['vendidos_ultimos_14_dias'] as int) > 0) {
        return '${p['nombre']} se agotó y lo sigues vendiendo. Repónlo pronto.';
      }
    }
    for (final p in products) {
      final perDay = (p['vendidos_ultimos_14_dias'] as int) / 14;
      if (perDay <= 0 || (p['stock'] as int) <= 0) continue;
      final days = ((p['stock'] as int) / perDay).floor();
      if (days <= 3)
        return '${p['nombre']} se acaba en ${days <= 1 ? 'un día' : '$days días'} al ritmo que vendes.';
    }
    for (final d in (snap['fiados'] as List).cast<Map<String, Object?>>()) {
      final days = d['dias_desde_ultimo_fiado'] as int?;
      if (days != null && days >= 7)
        return '${d['cliente']} lleva $days días sin pagar su fiado.';
    }
    return null;
  }

  // ---------- Fiados ----------

  Stream<List<CustomerBalance>> watchCustomerBalances() {
    return db
        .customSelect(
          '''
          SELECT c.*,
            COALESCE((SELECT SUM(s.total_cents) FROM sales s
                      WHERE s.customer_id = c.id AND s.method = 'fiado' AND s.deleted_at IS NULL), 0)
          - COALESCE((SELECT SUM(p.amount_cents) FROM credit_payments p
                      WHERE p.customer_id = c.id AND p.deleted_at IS NULL), 0) AS balance
          FROM customers c
          WHERE c.deleted_at IS NULL
          ORDER BY balance DESC, c.name
          ''',
          readsFrom: {db.customers, db.sales, db.creditPayments},
        )
        .watch()
        .map(
          (rows) => [
            for (final r in rows)
              CustomerBalance(db.customers.map(r.data), r.read<int>('balance')),
          ],
        );
  }

  Future<Customer> addCustomer(String name, {String? phone}) {
    return db
        .into(db.customers)
        .insertReturning(
          CustomersCompanion.insert(
            name: name,
            phone: Value(phone == null || phone.isEmpty ? null : phone),
          ),
        );
  }

  Future<void> addCreditPayment(
    String customerId,
    int amountCents,
    PayMethod method,
  ) {
    return db
        .into(db.creditPayments)
        .insert(
          CreditPaymentsCompanion.insert(
            customerId: customerId,
            amountCents: amountCents,
            method: method,
          ),
        );
  }

  /// Fiado sales and payments of one customer, newest first.
  Stream<List<({DateTime date, int cents, bool isPayment, String label})>>
  watchCustomerMovements(String customerId) {
    return db
        .customSelect(
          '''
          SELECT created_at AS date, total_cents AS cents, 0 AS is_payment, number, NULL AS method
            FROM sales WHERE customer_id = ?1 AND method = 'fiado' AND deleted_at IS NULL
          UNION ALL
          SELECT created_at, amount_cents, 1, NULL, method
            FROM credit_payments WHERE customer_id = ?1 AND deleted_at IS NULL
          ORDER BY date DESC
          ''',
          variables: [Variable.withString(customerId)],
          readsFrom: {db.sales, db.creditPayments},
        )
        .watch()
        .map(
          (rows) => [
            for (final r in rows)
              r.read<int>('is_payment') == 1
                  ? (
                      date: r.read<DateTime>('date'),
                      cents: r.read<int>('cents'),
                      isPayment: true,
                      label:
                          'Pago · ${PayMethod.values.byName(r.read<String>('method')).label}',
                    )
                  : (
                      date: r.read<DateTime>('date'),
                      cents: r.read<int>('cents'),
                      isPayment: false,
                      label:
                          'Venta #${r.read<int>('number').toString().padLeft(4, '0')}',
                    ),
          ],
        );
  }
}

extension PayMethodLabel on PayMethod {
  String get label => switch (this) {
    PayMethod.efectivo => 'Efectivo',
    PayMethod.yape => 'Yape',
    PayMethod.plin => 'Plin',
    PayMethod.tarjeta => 'Tarjeta',
    PayMethod.fiado => 'Fiado',
  };
}
