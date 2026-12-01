import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/money.dart';
import '../../core/theme.dart';
import '../../data/db.dart';
import '../../data/plan.dart';
import '../../data/providers.dart';
import '../../data/repository.dart';
import '../../widgets/common.dart';
import '../credit/customer_picker.dart';

Future<void> showCheckoutSheet(BuildContext context) {
  final messenger = ScaffoldMessenger.of(context);
  return showModalBottomSheet(
    useRootNavigator:
        true, // open above the floating nav bar, not inside the tab
    context: context,
    isScrollControlled: true,
    builder: (_) => _CheckoutSheet(messenger: messenger),
  );
}

class _CheckoutSheet extends ConsumerStatefulWidget {
  const _CheckoutSheet({required this.messenger});

  final ScaffoldMessengerState messenger;

  @override
  ConsumerState<_CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends ConsumerState<_CheckoutSheet> {
  PayMethod _method = PayMethod.efectivo;
  Customer? _customer;
  final _received = TextEditingController();
  bool _saving = false;
  String? _stockError;
  bool _limitReached = false;

  @override
  void dispose() {
    _received.dispose();
    super.dispose();
  }

  Future<void> _confirm(List<CartLine> lines) async {
    if (_method == PayMethod.fiado && _customer == null) {
      final picked = await pickCustomer(context);
      if (picked == null) return;
      setState(() => _customer = picked);
    }
    setState(() {
      _saving = true;
      _stockError = null;
    });
    // Only a plan known to be Gratis is limited: while it loads, never block a sale.
    final plan = ref.read(planProvider).value;
    try {
      final sale = await ref
          .read(repositoryProvider)
          .checkout(
            lines,
            _method,
            customerId: _customer?.id,
            monthlyLimit: plan == Plan.free ? Plan.freeMonthlySales : null,
          );
      ref.read(cartProvider.notifier).clear();
      if (!mounted) return;
      Navigator.pop(context);
      showSuccessSnackBar(
        widget.messenger,
        title: 'Venta registrada',
        details:
            '${soles(sale.totalCents)} · ${sale.method.label} · ${DateFormat.Hm().format(sale.createdAt)}',
      );
    } on StockUnavailableException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _stockError = error.message;
      });
    } on SalesLimitReachedException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _limitReached = true;
        _stockError = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lines = ref.watch(cartLinesProvider);
    final total = lines.fold<int>(0, (s, l) => s + l.subtotalCents);
    final received = parseCents(_received.text);
    final change = received == null ? null : received - total;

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
          Text('Cobrar', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(soles(total), style: amountStyle(38)),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in PayMethod.values)
                ChoiceChip(
                  label: Text(m.label),
                  selected: _method == m,
                  onSelected: (_) => setState(() => _method = m),
                  showCheckmark: false,
                  selectedColor: m == PayMethod.fiado
                      ? LumoColors.brand
                      : LumoColors.ink,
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
          const SizedBox(height: 16),
          if (_method == PayMethod.efectivo) ...[
            TextField(
              controller: _received,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Recibí (opcional)',
                prefixText: 'S/ ',
              ),
            ),
            if (change != null) ...[
              const SizedBox(height: 8),
              Text(
                change >= 0
                    ? 'Vuelto: ${soles(change)}'
                    : 'Faltan ${soles(-change)}',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: change >= 0
                      ? LumoColors.successInk
                      : LumoColors.dangerInk,
                  fontFeatures: tabular,
                ),
              ),
            ],
          ],
          if (_method == PayMethod.fiado)
            LumoCard(
              color: LumoColors.brandSoft,
              onTap: () async {
                final c = await pickCustomer(context);
                if (c != null) setState(() => _customer = c);
              },
              child: Row(
                children: [
                  const Icon(LucideIcons.user, color: LumoColors.brandInk),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _customer?.name ?? 'Elegir cliente',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: LumoColors.brandInk,
                      ),
                    ),
                  ),
                  const Icon(
                    LucideIcons.chevronRight,
                    color: LumoColors.brandInk,
                  ),
                ],
              ),
            ),
          if (_stockError != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: LumoColors.danger,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: LumoColors.dangerInk),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _stockError!,
                      style: const TextStyle(color: LumoColors.dangerInk),
                    ),
                  ),
                ],
              ),
            ),
            if (_limitReached) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () {
                  final router = GoRouter.of(context);
                  Navigator.pop(context);
                  router.push('/pro');
                },
                icon: const Icon(LucideIcons.crown),
                label: const Text('Ver planes'),
              ),
            ],
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving || lines.isEmpty ? null : () => _confirm(lines),
            child: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    _method == PayMethod.fiado
                        ? 'Anotar fiado'
                        : 'Confirmar venta',
                  ),
          ),
        ],
      ),
    );
  }
}
