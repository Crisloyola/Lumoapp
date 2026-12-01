import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:uuid/uuid.dart';

part 'db.g.dart';

const _uuid = Uuid();
String newId() => _uuid.v4();

/// Columns every synced table shares. Money is always stored in céntimos (int).
mixin Syncable on Table {
  TextColumn get id => text().clientDefault(newId)();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();

  /// Soft delete, so the deletion can be synced to other devices.
  DateTimeColumn get deletedAt => dateTime().nullable()();

  /// Null until the row reaches Supabase; reset to null on every local change.
  DateTimeColumn get syncedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class Products extends Table with Syncable {
  TextColumn get name => text().withLength(min: 1, max: 80)();
  TextColumn get category => text().withDefault(const Constant('General'))();
  IntColumn get priceCents => integer()();
  IntColumn get costCents => integer().withDefault(const Constant(0))();
  IntColumn get stock => integer().withDefault(const Constant(0))();

  /// Alert below this many units.
  IntColumn get minStock => integer().withDefault(const Constant(5))();
  TextColumn get barcode => text().nullable()();
}

class Customers extends Table with Syncable {
  TextColumn get name => text().withLength(min: 1, max: 80)();
  TextColumn get phone => text().nullable()();
}

/// How a sale was paid. `fiado` means the customer owes it.
enum PayMethod { efectivo, yape, plin, tarjeta, fiado }

class Sales extends Table with Syncable {
  /// Human-friendly running number per device, e.g. Venta #0128.
  IntColumn get number => integer()();
  IntColumn get totalCents => integer()();
  IntColumn get profitCents => integer()();
  TextColumn get method => textEnum<PayMethod>()();
  TextColumn get customerId => text().nullable().references(Customers, #id)();
}

class SaleItems extends Table with Syncable {
  TextColumn get saleId => text().references(Sales, #id)();
  TextColumn get productId => text().references(Products, #id)();

  /// Copied at sale time so later price edits don't rewrite history.
  TextColumn get productName => text()();
  IntColumn get quantity => integer()();
  IntColumn get priceCents => integer()();
  IntColumn get costCents => integer()();
}

/// Money a customer pays back against their fiado.
class CreditPayments extends Table with Syncable {
  TextColumn get customerId => text().references(Customers, #id)();
  IntColumn get amountCents => integer()();
  TextColumn get method => textEnum<PayMethod>()();
}

@DriftDatabase(tables: [Products, Customers, Sales, SaleItems, CreditPayments])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? driftDatabase(name: 'lumo'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
