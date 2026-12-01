import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lumo/data/db.dart';
import 'package:lumo/data/repository.dart';
import 'package:lumo/data/stock_forecast.dart';
import 'package:lumo/features/close/day_close_screen.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUpAll(() => initializeDateFormatting('es_PE'));

  // Monday 30 Nov 2026.
  final monday = DateTime(2026, 11, 30, 18);

  group('se agota el …', () {
    test('al ritmo de los últimos 14 días', () {
      // 14 sold in 14 days = 1 a day; 4 left -> Friday.
      final day = runOutDay(stock: 4, unitsSold: 14, today: monday)!;
      expect(day, DateTime(2026, 12, 4));
      expect(runOutLabel(day, monday), 'el viernes');
      // 3 a day; 4 left -> tomorrow.
      expect(runOutLabel(runOutDay(stock: 4, unitsSold: 42, today: monday)!, monday), 'mañana');
      expect(runOutLabel(runOutDay(stock: 1, unitsSold: 42, today: monday)!, monday), 'hoy');
      expect(runOutLabel(runOutDay(stock: 30, unitsSold: 14, today: monday)!, monday), 'en 30 días');
    });

    test('sin ventas no hay pronóstico; agotado es hoy', () {
      expect(runOutDay(stock: 4, unitsSold: 0, today: monday), isNull);
      expect(runOutDay(stock: 0, unitsSold: 0, today: monday), DateTime(2026, 11, 30));
    });

    test('avisa lo bajo y lo que se acaba pronto, lo más urgente primero', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = LumoRepository(db);
      Future<void> add(String name, int stock, int min) =>
          repo.saveProduct(name: name, category: 'G', priceCents: 100, costCents: 50, stock: stock, minStock: min);
      await add('Aceite', 0, 2); // out
      await add('Arroz', 4, 2); // above minimum, but sells 1 a day -> Friday
      await add('Lejía', 3, 5); // low, not selling
      await add('Sal', 50, 5); // fine
      final products = await repo.watchProducts().first;
      String id(String n) => products.firstWhere((p) => p.name == n).id;

      final alerts = stockAlerts(products, {id('Arroz'): 14, id('Sal'): 14}, monday);
      expect([for (final a in alerts) a.product.name], ['Aceite', 'Arroz', 'Lejía']);
      expect(alerts[0].text(monday), 'Aceite se agotó.');
      expect(alerts[1].text(monday), 'Arroz: quedan 4 unidades, se agota el viernes.');
      expect(alerts[2].text(monday), 'Lejía: quedan 3 unidades.');
    });
  });

  test('cierre del día: efectivo esperado, Yape/Plin, fiado y ganancia', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = LumoRepository(db);
    await repo.saveProduct(name: 'Arroz', category: 'G', priceCents: 420, costCents: 360, stock: 20, minStock: 2);
    final arroz = (await repo.watchProducts().first).single;
    final rosa = await repo.addCustomer('Rosa');

    await repo.checkout([CartLine(arroz, 2)], PayMethod.efectivo); // 8.40
    await repo.checkout([CartLine(arroz, 1)], PayMethod.yape); // 4.20
    await repo.checkout([CartLine(arroz, 1)], PayMethod.plin); // 4.20
    await repo.checkout([CartLine(arroz, 3)], PayMethod.fiado, customerId: rosa.id); // 12.60
    await repo.addCreditPayment(rosa.id, 500, PayMethod.efectivo);

    final r = await repo.watchReport(DateTime.now(), days: 1).first;
    expect(r.salesCount, 4);
    expect(r.salesCents, 2940);
    expect(r.profitCents, 7 * 60);
    expect(r.salesByMethod[PayMethod.fiado], 1260);
    expect(r.days, hasLength(1));
    // Cash sales + fiado paid back in cash; Yape, Plin and fiado don't go in the drawer.
    expect(expectedCashCents(r), 840 + 500);

    final text = dayCloseText(r, day: DateTime.now(), openingCents: 5000);
    expect(text, contains('Efectivo esperado en caja: S/ 63.40'));
    expect(text, contains('• Fiado (por cobrar): S/ 12.60'));
    expect(text, contains('Ganancia: S/ 4.20'));

    final yesterday = await repo.watchReport(DateTime.now().subtract(const Duration(days: 1)), days: 1).first;
    expect(yesterday.salesCount, 0);
  });

  test('el plan Gratis no registra ventas pasado su límite', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = LumoRepository(db);
    await repo.saveProduct(name: 'Pan', category: 'G', priceCents: 120, costCents: 80, stock: 10, minStock: 2);
    final pan = (await repo.watchProducts().first).single;

    await repo.checkout([CartLine(pan, 1)], PayMethod.efectivo, monthlyLimit: 2);
    await repo.checkout([CartLine(pan, 1)], PayMethod.efectivo, monthlyLimit: 2);
    await expectLater(
      repo.checkout([CartLine(pan, 1)], PayMethod.efectivo, monthlyLimit: 2),
      throwsA(isA<SalesLimitReachedException>()),
    );
    // Nothing was written by the blocked sale.
    expect(await repo.watchSalesThisMonth().first, 2);
    expect((await repo.watchProducts().first).single.stock, 8);
    // Paid plans pass no limit.
    await repo.checkout([CartLine(pan, 1)], PayMethod.efectivo);
    expect(await repo.watchSalesThisMonth().first, 3);
  });
}
