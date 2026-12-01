import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/env.dart';
import 'providers.dart';
import 'sync_controller.dart';

/// Same plans and limits as the landing (cuadra-landing/src/lib/data.ts).
enum Plan {
  free('Gratis', monthlyCents: 0, yearlyCents: 0),
  pro('Pro', monthlyCents: 2990, yearlyCents: 29900),
  negocio('Negocio', monthlyCents: 5990, yearlyCents: 59900);

  const Plan(this.label, {required this.monthlyCents, required this.yearlyCents});
  final String label;
  final int monthlyCents;
  final int yearlyCents;

  static const freeMonthlySales = 300;
  static const freeMonthlyAi = 10;
  static const trialDays = 7;

  bool get isPaid => this != Plan.free;

  static Plan fromName(String? name) => switch (name) {
    'pro' => Plan.pro,
    'negocio' => Plan.negocio,
    _ => Plan.free,
  };
}

/// What each plan includes, for the plans screen.
const planFeatures = {
  Plan.free: ['Hasta 300 ventas al mes', 'Inventario y fiados', '1 vendedor', 'Lumo IA: 10 preguntas al mes'],
  Plan.pro: [
    'Ventas ilimitadas',
    'Lumo IA ilimitado',
    'Reportes y exportación',
    'Recordatorios de fiados por WhatsApp',
    'Hasta 2 vendedores',
  ],
  Plan.negocio: ['Todo lo de Pro', 'Hasta 3 locales', 'Hasta 5 vendedores', 'Soporte prioritario por WhatsApp'],
};

/// The signed-in user's plan. Read from Supabase (only the server can change it)
/// and cached on the phone, so it is known offline too.
final planProvider = FutureProvider<Plan>((ref) async {
  final user = ref.watch(authUserProvider).value;
  if (!Env.hasSupabase || user == null) return Plan.free;

  final prefs = SharedPreferencesAsync();
  final key = 'plan.${user.id}';
  try {
    final name = await Supabase.instance.client.rpc<String>('my_plan');
    await prefs.setString(key, name);
    return Plan.fromName(name);
  } catch (_) {
    return Plan.fromName(await prefs.getString(key)); // offline: last known plan
  }
});

/// Sales this month and how close the Gratis plan is to its limit.
final salesThisMonthProvider = StreamProvider<int>((ref) => ref.watch(repositoryProvider).watchSalesThisMonth());
