import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/contact.dart';
import '../../core/env.dart';
import '../../core/theme.dart';
import '../../data/plan.dart';
import '../../data/providers.dart';
import '../../data/sync.dart';
import '../../data/sync_controller.dart';
import '../../widgets/common.dart';

/// Cuenta y respaldo: iniciar sesión con un código al correo y ver la sincronización.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authUserProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Cuenta y respaldo')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            if (!Env.hasSupabase)
              const EmptyState(
                icon: LucideIcons.cloudOff,
                title: 'Respaldo no disponible',
                text: 'Esta versión funciona solo en el celular. Tus ventas siguen guardándose aquí.',
              )
            else if (user != null)
              _SignedIn(user: user),
          ],
        ),
      ),
    );
  }
}

class _SignedIn extends ConsumerWidget {
  const _SignedIn({required this.user});
  final User user;

  /// Uploads what it can, warns about anything still pending, then clears this phone
  /// so the next account that signs in here doesn't see this business's data.
  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(repositoryProvider);
    await ref.read(syncProvider.notifier).syncNow();
    final pending = await repo.countUnsynced();
    if (!context.mounted) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Cerrar sesión?'),
        content: Text(
          pending == 0
              ? 'Todo está respaldado. Al volver a ingresar con tu correo, tus datos se descargan otra vez.'
              : 'Hay $pending cambios que aún no se respaldan porque no hay internet. '
                    'Si cierras sesión ahora se pierden. Conéctate y espera a que se sincronice.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(
              pending == 0 ? 'Cerrar sesión' : 'Cerrar y perderlos',
              style: TextStyle(color: pending == 0 ? null : LumoColors.dangerInk),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;

    // Sign out first so no sync can run between the wipe and the sign-out.
    await Supabase.instance.client.auth.signOut();
    await repo.wipeLocalData();
    await SyncEngine.resetCursors(user.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(syncProvider);
    final status = sync.running
        ? 'Sincronizando…'
        : sync.error ??
              (sync.lastSync == null
                  ? 'Aún no se sincroniza.'
                  : 'Respaldado ${DateFormat("d 'de' MMM, HH:mm").format(sync.lastSync!)}');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LumoCard(
          child: Row(
            children: [
              Icon(
                sync.error != null ? LucideIcons.cloudOff : LucideIcons.cloudCheck,
                color: sync.error != null ? LumoColors.warningInk : LumoColors.successInk,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(businessName(user) ?? 'Tu negocio', style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(user.email ?? '', style: const TextStyle(fontSize: 14, color: LumoColors.muted)),
                    const SizedBox(height: 2),
                    Text(status, style: const TextStyle(fontSize: 14, color: LumoColors.muted)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const _PlanRow(),
        const SizedBox(height: 12),
        _SupportRow(user: user),
        const SizedBox(height: 12),
        const Text(
          'Tus productos, ventas y fiados se guardan en el celular y se copian a tu cuenta cuando hay internet. '
          'Si cambias de celular, inicia sesión con el mismo correo y aparecen solos.',
          style: TextStyle(color: LumoColors.muted, height: 1.4),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: sync.running ? null : () => ref.read(syncProvider.notifier).syncNow(),
          icon: const Icon(LucideIcons.refreshCw),
          label: const Text('Sincronizar ahora'),
        ),
        const SizedBox(height: 8),
        TextButton(onPressed: sync.running ? null : () => _signOut(context, ref), child: const Text('Cerrar sesión')),
      ],
    );
  }
}

/// Business name given at sign-up, if any.
String? businessName(User? user) {
  final name = user?.userMetadata?['business_name'];
  return name is String && name.trim().isNotEmpty ? name.trim() : null;
}

class _PlanRow extends ConsumerWidget {
  const _PlanRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(planProvider).value ?? Plan.free;
    return LumoCard(
      onTap: () => context.push('/pro'),
      child: Row(
        children: [
          const Icon(LucideIcons.crown, color: LumoColors.brand),
          const SizedBox(width: 12),
          Expanded(
            child: Text('Plan ${plan.label}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
          ),
          Text(
            plan.isPaid ? 'Ver plan' : 'Pasar a Pro',
            style: const TextStyle(color: LumoColors.brandInk, fontWeight: FontWeight.w700),
          ),
          const Icon(LucideIcons.chevronRight, color: LumoColors.brandInk),
        ],
      ),
    );
  }
}

/// WhatsApp help. Negocio gets "Soporte prioritario": its message is tagged so the
/// team answers it first.
class _SupportRow extends ConsumerWidget {
  const _SupportRow({required this.user});
  final User user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final priority = ref.watch(planProvider).value == Plan.negocio;
    return LumoCard(
      color: priority ? LumoColors.success : LumoColors.surface,
      onTap: () async {
        final ok = await openWhatsApp(
          supportMessage(priority: priority, email: user.email, business: businessName(user)),
          phone: supportWhatsApp,
        );
        if (!ok && context.mounted) {
          showLumoSnack(context, 'No se pudo abrir WhatsApp. Escríbenos a $supportEmail', type: LumoNoticeType.error);
        }
      },
      child: Row(
        children: [
          Icon(LucideIcons.messageCircle, color: priority ? LumoColors.successInk : LumoColors.brand),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  priority ? 'Soporte prioritario por WhatsApp' : 'Ayuda por WhatsApp',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
                Text(
                  priority ? 'Plan Negocio: te atendemos primero.' : '¿Algo no funciona o tienes una duda? Escríbenos.',
                  style: const TextStyle(fontSize: 14, color: LumoColors.muted),
                ),
              ],
            ),
          ),
          const Icon(LucideIcons.chevronRight, color: LumoColors.muted),
        ],
      ),
    );
  }
}
