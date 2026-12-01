import 'package:drift/drift.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'db.dart';

/// One local table and how to rebuild its rows from JSON.
class SyncTable<T extends Table, D extends DataClass> {
  SyncTable(this.table, this.fromJson);
  final TableInfo<T, D> table;
  final D Function(Map<String, dynamic>) fromJson;

  String get name => table.actualTableName;

  GeneratedColumn column(String sqlName) => table.$columns.firstWhere((c) => c.name == sqlName);
}

/// Parents before children, so a pulled sale item never arrives before its sale.
List<SyncTable> syncTables(AppDatabase db) => [
  SyncTable(db.products, Product.fromJson),
  SyncTable(db.customers, Customer.fromJson),
  SyncTable(db.sales, Sale.fromJson),
  SyncTable(db.saleItems, SaleItem.fromJson),
  SyncTable(db.creditPayments, CreditPayment.fromJson),
];

/// Writes pulled server rows into the local table, keeping newer local edits.
///
/// Upserts (ON CONFLICT DO UPDATE) instead of INSERT OR REPLACE: REPLACE deletes the
/// old row first, which breaks foreign keys, e.g. a product that already has sale items.
Future<void> mergeRemoteRows(AppDatabase db, SyncTable t, List<Map<String, dynamic>> rows, {DateTime? now}) async {
  final syncedAt = now ?? DateTime.now();
  final idCol = t.column('id') as GeneratedColumn<String>;
  final ids = [for (final r in rows) r['id'] as String];
  final local = {
    for (final d in await (db.select(t.table)..where((_) => idCol.isIn(ids))).get())
      d.toJson()['id'] as String: d.toJson(),
  };

  final incoming = [
    for (final r in rows) fromServer(r, syncedAt: syncedAt),
  ].where((json) => shouldApplyRemote(local[json['id']], json));
  // Skipping empty batches matters: every write wakes the auto-sync listener.
  if (incoming.isEmpty) return;
  await db.batch((b) {
    b.insertAllOnConflictUpdate(t.table, [for (final json in incoming) t.fromJson(json) as Insertable<DataClass>]);
  });
}

/// Two-way sync between the local drift tables and Supabase.
///
/// Push: every row with `syncedAt == null` is upserted, then marked synced.
/// Pull: rows whose `server_updated_at` is newer than the last pull are merged in;
/// a newer local unsynced edit wins (last write wins by `updatedAt`).
class SyncEngine {
  SyncEngine(this.db, this.client);
  final AppDatabase db;
  final SupabaseClient client;

  static const _pageSize = 500;

  /// Late commits can carry a slightly older server timestamp; re-reading a small
  /// window is harmless because merging is idempotent.
  static const _pullOverlap = Duration(minutes: 2);

  late final tables = syncTables(db);

  Future<void> run() async {
    final user = client.auth.currentUser;
    if (user == null) return;
    final prefs = SharedPreferencesAsync();
    for (final t in tables) {
      await _push(t, user.id);
    }
    for (final t in tables) {
      await _pull(t, user.id, prefs);
    }
  }

  Future<void> _push(SyncTable t, String userId) async {
    final syncedAt = t.column('synced_at');
    final dirty = await (db.select(t.table)..where((_) => syncedAt.isNull())).get();

    for (var i = 0; i < dirty.length; i += _pageSize) {
      final page = dirty.sublist(i, (i + _pageSize).clamp(0, dirty.length));
      await client.from(t.name).upsert([for (final row in page) toServer(row.toJson(), userId)]);

      // Mark synced only if the row wasn't edited again while we were uploading.
      final now = DateTime.now();
      await db.batch((b) {
        for (final row in page) {
          final json = row.toJson();
          b.customStatement('UPDATE ${t.name} SET synced_at = ? WHERE id = ? AND updated_at = ?', [
            _sqlDate(now),
            json['id'],
            _sqlDate(DateTime.fromMillisecondsSinceEpoch(json['updatedAt'] as int)),
          ]);
        }
      });
    }
  }

  Future<void> _pull(SyncTable t, String userId, SharedPreferencesAsync prefs) async {
    final key = 'sync.$userId.${t.name}';
    final saved = await prefs.getString(key);
    var cursor = saved == null ? null : DateTime.parse(saved).subtract(_pullOverlap).toUtc().toIso8601String();

    while (true) {
      var query = client.from(t.name).select();
      if (cursor != null) query = query.gte('server_updated_at', cursor);
      final rows = await query.order('server_updated_at').limit(_pageSize);
      if (rows.isEmpty) break;

      await mergeRemoteRows(db, t, rows);
      final last = rows.last['server_updated_at'] as String;
      await prefs.setString(key, last);
      if (rows.length < _pageSize || last == cursor) break;
      cursor = last;
    }
  }

  /// After wiping local data, the next pull must start from scratch.
  static Future<void> resetCursors(String userId) async {
    final prefs = SharedPreferencesAsync();
    await prefs.clear(
      allowList: {
        for (final t in ['products', 'customers', 'sales', 'sale_items', 'credit_payments']) 'sync.$userId.$t',
      },
    );
  }

  /// Matches how drift stores DateTime by default (unix seconds).
  int _sqlDate(DateTime d) => d.millisecondsSinceEpoch ~/ 1000;
}

/// Last write wins by `updatedAt`. Ties keep the local row: either it is the same
/// data coming back from our own push, or a local edit that still has to go up.
bool shouldApplyRemote(Map<String, dynamic>? local, Map<String, dynamic> remote) {
  if (local == null) return true;
  return (remote['updatedAt'] as int) > (local['updatedAt'] as int);
}

const _dateKeys = {'createdAt', 'updatedAt', 'deletedAt'};

/// Local drift JSON (camelCase, dates in ms) -> Supabase row (snake_case, ISO UTC).
Map<String, dynamic> toServer(Map<String, dynamic> local, String ownerId) {
  return {
    for (final MapEntry(:key, :value) in local.entries)
      if (key != 'syncedAt')
        _snake(key): _dateKeys.contains(key) && value != null
            ? DateTime.fromMillisecondsSinceEpoch(value as int, isUtc: true).toIso8601String()
            : value,
    'owner_id': ownerId,
  };
}

/// Supabase row -> local drift JSON, marked as synced.
Map<String, dynamic> fromServer(Map<String, dynamic> row, {required DateTime syncedAt}) {
  return {
    for (final MapEntry(:key, :value) in row.entries)
      if (key != 'owner_id' && key != 'server_updated_at')
        _camel(key): _dateKeys.contains(_camel(key)) && value != null
            ? DateTime.parse(value as String).millisecondsSinceEpoch
            : value,
    'syncedAt': syncedAt.millisecondsSinceEpoch,
  };
}

String _snake(String s) => s.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');
String _camel(String s) => s.replaceAllMapped(RegExp('_([a-z])'), (m) => m[1]!.toUpperCase());
