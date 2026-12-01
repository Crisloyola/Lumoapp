import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/money.dart';
import '../../core/theme.dart';
import '../../data/db.dart';
import '../../data/providers.dart';
import '../../data/repository.dart';
import '../../widgets/common.dart';
import 'customer_picker.dart';

class CreditScreen extends ConsumerWidget {
  const CreditScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balances = ref.watch(customerBalancesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Fiados')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'nuevo-cliente',
        onPressed: () => showNewCustomerForm(context),
        icon: const Icon(LucideIcons.userPlus),
        label: const Text('Cliente'),
      ),
      body: SafeArea(
        top: false,
        child: balances.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (all) {
            if (all.isEmpty) {
              return const EmptyState(
                icon: LucideIcons.usersRound,
                title: 'Nadie te debe',
                text:
                    'Cuando cobres una venta como "Fiado", el cliente y su deuda aparecerán aquí.',
              );
            }
            final owed = all.fold<int>(
              0,
              (s, c) => s + (c.balanceCents > 0 ? c.balanceCents : 0),
            );
            final debtors = all.where((c) => c.balanceCents > 0).length;

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
              children: [
                LumoCard(
                  color: LumoColors.ink,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Te deben',
                        style: TextStyle(color: Colors.white60),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        soles(owed),
                        style: amountStyle(30, color: Colors.white),
                      ),
                      Text(
                        '$debtors ${debtors == 1 ? 'cliente' : 'clientes'} con deuda',
                        style: const TextStyle(color: LumoColors.sun),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                for (final c in all)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: LumoCard(
                      onTap: () => showModalBottomSheet(
                        useRootNavigator:
                            true, // open above the floating nav bar, not inside the tab

                        context: context,
                        isScrollControlled: true,
                        builder: (_) => _CustomerSheet(
                          customerId: c.customer.id,
                          messenger: ScaffoldMessenger.of(context),
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: LumoColors.sand,
                            foregroundColor: LumoColors.ink,
                            child: Text(
                              c.customer.name.characters.first.toUpperCase(),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              c.customer.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          c.balanceCents > 0
                              ? Pill(
                                  soles(c.balanceCents),
                                  background: LumoColors.brandSoft,
                                  foreground: LumoColors.brandInk,
                                )
                              : const Pill(
                                  'Al día',
                                  background: LumoColors.success,
                                  foreground: LumoColors.successInk,
                                ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CustomerSheet extends ConsumerWidget {
  const _CustomerSheet({required this.customerId, required this.messenger});

  final String customerId;
  final ScaffoldMessengerState messenger;

  Future<void> _remind(BuildContext context, Customer c, int balance) async {
    final text =
        'Hola ${c.name.split(' ').first}, te saludamos de la tienda. '
        'Te recordamos que tienes un saldo pendiente de ${soles(balance)}. ¡Gracias!';
    final uri = Uri.parse(
      'https://wa.me/51${c.phone}?text=${Uri.encodeComponent(text)}',
    );
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        context.mounted) {
      showLumoSnack(
        context,
        'No se pudo abrir WhatsApp',
        type: LumoNoticeType.error,
        aboveFloatingNav: true,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all =
        ref.watch(customerBalancesProvider).value ?? const <CustomerBalance>[];
    final match = all.where((c) => c.customer.id == customerId);
    if (match.isEmpty) return const SizedBox(height: 200);
    final cb = match.first;
    final movements =
        ref.watch(_movementsProvider(customerId)).value ?? const [];
    final hasPhone = (cb.customer.phone ?? '').isNotEmpty;

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              cb.customer.name,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              cb.balanceCents > 0
                  ? 'Debe ${soles(cb.balanceCents)}'
                  : 'Está al día',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.8,
                color: cb.balanceCents > 0
                    ? LumoColors.brandInk
                    : LumoColors.successInk,
                fontFeatures: tabular,
              ),
            ),
            const SizedBox(height: 16),
            if (cb.balanceCents > 0) ...[
              FilledButton(
                onPressed: () => showModalBottomSheet(
                  useRootNavigator:
                      true, // open above the floating nav bar, not inside the tab

                  context: context,
                  isScrollControlled: true,
                  builder: (_) => _PaymentForm(
                    customer: cb.customer,
                    balance: cb.balanceCents,
                    messenger: messenger,
                  ),
                ),
                child: const Text('Registrar pago'),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: hasPhone
                    ? () => _remind(context, cb.customer, cb.balanceCents)
                    : null,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF25D366),
                  foregroundColor: const Color(0xFF075E54),
                ),
                icon: const Icon(LucideIcons.messageCircle),
                label: Text(
                  hasPhone ? 'Recordar por WhatsApp' : 'Sin celular registrado',
                ),
              ),
              const SizedBox(height: 16),
            ],
            Text('Movimientos', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Expanded(
              child: ListView(
                children: [
                  for (final m in movements)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(m.label),
                      subtitle: Text(DateFormat("d MMM, HH:mm").format(m.date)),
                      trailing: Text(
                        '${m.isPayment ? '−' : '+'} ${soles(m.cents)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: m.isPayment
                              ? LumoColors.successInk
                              : LumoColors.ink,
                          fontFeatures: tabular,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final _movementsProvider = StreamProvider.family(
  (ref, String customerId) =>
      ref.watch(repositoryProvider).watchCustomerMovements(customerId),
);

class _PaymentForm extends ConsumerStatefulWidget {
  const _PaymentForm({
    required this.customer,
    required this.balance,
    required this.messenger,
  });

  final Customer customer;
  final int balance;
  final ScaffoldMessengerState messenger;

  @override
  ConsumerState<_PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends ConsumerState<_PaymentForm> {
  late final _amount = TextEditingController(
    text: centsToInput(widget.balance),
  );
  PayMethod _method = PayMethod.efectivo;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final cents = parseCents(_amount.text);
    if (cents == null || cents <= 0)
      return setState(() => _error = 'Monto no válido');
    if (cents > widget.balance)
      return setState(
        () => _error = 'Es más de lo que debe (${soles(widget.balance)})',
      );
    await ref
        .read(repositoryProvider)
        .addCreditPayment(widget.customer.id, cents, _method);
    if (!mounted) return;
    final navigator = Navigator.of(context, rootNavigator: true);
    final details =
        '${soles(cents)} · ${_method.label} · ${DateFormat.Hm().format(DateTime.now())}';
    navigator
      ..pop()
      ..pop();
    showSuccessSnackBar(
      widget.messenger,
      title: 'Pago registrado',
      details: details,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Pago de ${widget.customer.name}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _amount,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Monto',
              prefixText: 'S/ ',
              errorText: _error,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final m in PayMethod.values.where(
                (m) => m != PayMethod.fiado,
              ))
                ChoiceChip(
                  label: Text(m.label),
                  selected: _method == m,
                  onSelected: (_) => setState(() => _method = m),
                  showCheckmark: false,
                  selectedColor: LumoColors.ink,
                  labelStyle: TextStyle(
                    color: _method == m ? Colors.white : LumoColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                  side: BorderSide.none,
                  backgroundColor: LumoColors.surface,
                  shape: const StadiumBorder(),
                ),
            ],
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: _save, child: const Text('Registrar pago')),
        ],
      ),
    );
  }
}
