import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumo/core/money.dart';
import 'package:lumo/data/db.dart';
import 'package:lumo/data/repository.dart';
import 'package:lumo/widgets/common.dart';
import 'package:lumo/widgets/floating_nav.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late LumoRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = LumoRepository(db);
  });
  tearDown(() => db.close());

  testWidgets('los avisos dejan libre la navegación flotante', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            padding: EdgeInsets.only(bottom: floatingNavSpace),
          ),
          child: Builder(
            builder: (builderContext) {
              context = builderContext;
              return const Scaffold();
            },
          ),
        ),
      ),
    );

    showLumoSnack(context, 'Venta registrada');
    await tester.pump();

    final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(
      snackBar.margin?.resolve(TextDirection.ltr).bottom,
      greaterThan(floatingNavSpace),
    );
  });

  test('los montos se escriben como en Perú', () {
    expect(soles(420), 'S/ 4.20');
    expect(soles(123450), 'S/ 1,234.50');
    expect(soles(-990), '-S/ 9.90');
  });

  test('parseCents acepta formatos comunes', () {
    expect(parseCents('4.2'), 420);
    expect(parseCents('4,20'), 420);
    expect(parseCents('S/ 29.90'), 2990);
    expect(parseCents('abc'), null);
    expect(parseCents('1.2.3'), null);
  });

  test('una venta descuenta stock y calcula ganancia', () async {
    await repo.saveProduct(
      name: 'Gaseosa',
      category: 'Bebidas',
      priceCents: 250,
      costCents: 200,
      stock: 10,
      minStock: 3,
    );
    final p = (await repo.watchProducts().first).single;

    final sale = await repo.checkout([CartLine(p, 3)], PayMethod.efectivo);

    expect(sale.number, 1);
    expect(sale.totalCents, 750);
    expect(sale.profitCents, 150);
    final items = await repo.saleItems(sale.id);
    expect(items.single.productName, 'Gaseosa');
    expect(items.single.quantity, 3);
    expect((await repo.watchProducts().first).single.stock, 7);
    expect((await repo.watchToday().first).totalCents, 750);
  });

  test('el saldo de fiado baja con los pagos', () async {
    await repo.saveProduct(
      name: 'Arroz',
      category: 'Abarrotes',
      priceCents: 420,
      costCents: 360,
      stock: 5,
      minStock: 2,
    );
    final p = (await repo.watchProducts().first).single;
    final rosa = await repo.addCustomer('Rosa', phone: '987654321');

    await repo.checkout([CartLine(p, 2)], PayMethod.fiado, customerId: rosa.id);
    expect((await repo.customerById(rosa.id))?.name, 'Rosa');
    expect((await repo.watchCustomerBalances().first).single.balanceCents, 840);

    await repo.addCreditPayment(rosa.id, 500, PayMethod.yape);
    expect((await repo.watchCustomerBalances().first).single.balanceCents, 340);

    final moves = await repo.watchCustomerMovements(rosa.id).first;
    expect(moves.length, 2);
    expect(moves.where((m) => m.isPayment).single.label, 'Pago · Yape');
  });

  test('cerrar sesión borra los datos del celular', () async {
    await repo.saveProduct(
      name: 'Arroz',
      category: 'Abarrotes',
      priceCents: 420,
      costCents: 360,
      stock: 5,
      minStock: 2,
    );
    final p = (await repo.watchProducts().first).single;
    final rosa = await repo.addCustomer('Rosa');
    await repo.checkout([CartLine(p, 1)], PayMethod.fiado, customerId: rosa.id);
    await repo.addCreditPayment(rosa.id, 100, PayMethod.yape);
    expect(await repo.countUnsynced(), 5);

    await repo.wipeLocalData();

    expect(await repo.countUnsynced(), 0);
    expect(await repo.watchProducts().first, isEmpty);
    expect(await repo.watchCustomerBalances().first, isEmpty);
    expect(await repo.watchRecentSales().first, isEmpty);
  });

  test(
    'el resumen para Lumo IA trae ventas, stock en riesgo y fiados sin teléfonos',
    () async {
      await repo.saveProduct(
        name: 'Gaseosa',
        category: 'Bebidas',
        priceCents: 250,
        costCents: 200,
        stock: 40,
        minStock: 5,
      );
      await repo.saveProduct(
        name: 'Arroz',
        category: 'Abarrotes',
        priceCents: 420,
        costCents: 360,
        stock: 2,
        minStock: 5,
      );
      final products = await repo.watchProducts().first;
      final arroz = products.firstWhere((p) => p.name == 'Arroz');
      final rosa = await repo.addCustomer('Rosa', phone: '987654321');
      await repo.checkout(
        [CartLine(arroz, 2)],
        PayMethod.fiado,
        customerId: rosa.id,
      );
      await repo.checkout([
        CartLine(products.firstWhere((p) => p.name == 'Gaseosa'), 1),
      ], PayMethod.yape);

      final snap = await repo.aiSnapshot();
      final today = snap['ventas_hoy'] as Map;
      expect(today['total_cents'], 1090);
      expect(today['cantidad'], 2);
      expect(today['por_metodo_cents'], {'fiado': 840, 'yape': 250});

      final first = (snap['productos'] as List).first as Map;
      expect(first['nombre'], 'Arroz'); // most at risk first
      expect(first['stock'], 0);
      expect(first['vendidos_ultimos_14_dias'], 2);

      final fiados = snap['fiados'] as List;
      expect(fiados.single, {
        'cliente': 'Rosa',
        'debe_cents': 840,
        'dias_desde_ultimo_fiado': 0,
      });
      expect(snap.toString(), isNot(contains('987654321')));

      expect(await repo.watchSalesThisMonth().first, 2);
      // Arroz ran out and it is still selling.
      expect(
        await repo.localTip(),
        'Arroz se agotó y lo sigues vendiendo. Repónlo pronto.',
      );
    },
  );
}
