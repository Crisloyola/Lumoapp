import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumo/data/db.dart';
import 'package:lumo/data/repository.dart';
import 'package:lumo/data/sync.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('una venta viaja al servidor y vuelve igual', () async {
    final phoneA = AppDatabase(NativeDatabase.memory());
    final phoneB = AppDatabase(NativeDatabase.memory());
    addTearDown(phoneA.close);
    addTearDown(phoneB.close);

    final repo = LumoRepository(phoneA);
    await repo.saveProduct(name: 'Arroz', category: 'Abarrotes', priceCents: 420, costCents: 360, stock: 5, minStock: 2);
    final p = (await repo.watchProducts().first).single;
    final rosa = await repo.addCustomer('Rosa');
    final sale = await repo.checkout([CartLine(p, 2)], PayMethod.fiado, customerId: rosa.id);

    final server = toServer(sale.toJson(), 'user-1');
    expect(server['owner_id'], 'user-1');
    expect(server['total_cents'], 840);
    expect(server['customer_id'], rosa.id);
    expect(server['method'], 'fiado');
    expect(server['created_at'], endsWith('Z'));
    expect(server.containsKey('synced_at'), isFalse);

    // Supabase adds its own columns and answers with an offset instead of Z.
    final reply = {
      ...server,
      'created_at': (server['created_at'] as String).replaceFirst('Z', '+00:00'),
      'server_updated_at': '2026-11-30T12:00:00.000001+00:00',
    };
    final tablesB = syncTables(phoneB);
    final synced = DateTime(2026, 11, 30);
    await mergeRemoteRows(phoneB, tablesB[1], [toServer(rosa.toJson(), 'user-1')], now: synced);
    await mergeRemoteRows(phoneB, tablesB[2], [reply], now: synced);

    final copy = await phoneB.select(phoneB.sales).getSingle();
    expect(copy.copyWith(syncedAt: const Value(null)), sale);
    expect(copy.syncedAt, DateTime(2026, 11, 30));
  });

  test('actualizar un producto que ya tiene ventas no rompe las llaves foráneas', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = LumoRepository(db);
    final tables = syncTables(db);

    await repo.saveProduct(name: 'Gaseosa', category: 'Bebidas', priceCents: 250, costCents: 200, stock: 10, minStock: 3);
    final p = (await repo.watchProducts().first).single;
    await repo.checkout([CartLine(p, 1)], PayMethod.efectivo);
    final sold = (await repo.watchProducts().first).single;

    final remote = toServer(sold.toJson(), 'user-1')
      ..['price_cents'] = 300
      ..['updated_at'] = sold.updatedAt.add(const Duration(minutes: 1)).toUtc().toIso8601String();
    await mergeRemoteRows(db, tables[0], [remote]);

    final after = (await repo.watchProducts().first).single;
    expect(after.priceCents, 300);
    expect(after.stock, 9);
    expect(after.syncedAt, isNotNull);
    expect(await db.select(db.saleItems).get(), hasLength(1));
  });

  test('gana el cambio más reciente', () {
    final local = {'id': 'a', 'updatedAt': 2000, 'syncedAt': null};
    expect(shouldApplyRemote(null, {'id': 'a', 'updatedAt': 1000}), isTrue);
    expect(shouldApplyRemote(local, {'id': 'a', 'updatedAt': 3000}), isTrue);
    expect(shouldApplyRemote(local, {'id': 'a', 'updatedAt': 2000}), isFalse);
    expect(shouldApplyRemote(local, {'id': 'a', 'updatedAt': 1000}), isFalse);
  });
}
