import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/env.dart';
import 'providers.dart';
import 'sync.dart';

/// Signed-in Supabase user, or null (also null when Supabase isn't configured).
final authUserProvider = StreamProvider<User?>((ref) {
  if (!Env.hasSupabase) return Stream.value(null);
  final auth = Supabase.instance.client.auth;
  return auth.onAuthStateChange.map((e) => e.session?.user).distinct((a, b) => a?.id == b?.id);
});

class SyncState {
  const SyncState({this.running = false, this.lastSync, this.error});
  final bool running;
  final DateTime? lastSync;
  final String? error;
}

/// Runs a sync on sign-in, when the app comes back to the foreground, a few seconds
/// after any local change, and on demand. Never blocks the UI: sales keep working offline.
class SyncController extends Notifier<SyncState> {
  static const _debounce = Duration(seconds: 5);

  Timer? _timer;
  bool _again = false;

  @override
  SyncState build() {
    if (!Env.hasSupabase) return const SyncState();

    final user = ref.watch(authUserProvider).value;
    if (user == null) return const SyncState();

    final db = ref.watch(databaseProvider);
    final changes = db.tableUpdates().listen((_) => _schedule());
    final lifecycle = AppLifecycleListener(onResume: syncNow);
    ref.onDispose(() {
      changes.cancel();
      lifecycle.dispose();
      _timer?.cancel();
    });

    Future.microtask(syncNow);
    return const SyncState();
  }

  void _schedule() {
    if (state.running) {
      // Could be a sale made mid-sync; run once more afterwards (our own writes settle in one extra pass).
      _again = true;
      return;
    }
    _timer?.cancel();
    _timer = Timer(_debounce, syncNow);
  }

  Future<void> syncNow() async {
    if (!Env.hasSupabase || ref.read(authUserProvider).value == null) return;
    if (state.running) {
      _again = true;
      return;
    }
    _timer?.cancel();
    state = SyncState(running: true, lastSync: state.lastSync);
    try {
      await SyncEngine(ref.read(databaseProvider), Supabase.instance.client).run();
      state = SyncState(lastSync: DateTime.now());
    } catch (e) {
      debugPrint('[sync] $e');
      state = SyncState(lastSync: state.lastSync, error: 'No se pudo sincronizar. Se reintentará con internet.');
    }
    if (_again) {
      _again = false;
      _schedule();
    }
  }
}

final syncProvider = NotifierProvider<SyncController, SyncState>(SyncController.new);
