import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/money.dart';
import '../../core/theme.dart';
import '../../data/db.dart';
import '../../data/providers.dart';
import '../../data/repository.dart';
import '../../widgets/common.dart';
import '../credit/customer_picker.dart';

Future<void> showCheckoutSheet(BuildContext context) {
  return showModalBottomSheet(
    useRootNavigator: true, // open above the floating nav bar, not inside the tab
    context: context,
    isScrollControlled: true,
    builder: (_) => const _CheckoutSheet(),
  );
}

class _CheckoutSheet extends ConsumerStatefulWidget {
  const _CheckoutSheet();

  @override
  ConsumerState<_CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends ConsumerState<_CheckoutSheet> {
  PayMethod _method = PayMethod.efectivo;
  Customer? _customer;
  final _received = TextEditingController();
  bool _saving = false;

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
    setState(() => _saving = true);
    final sale = await ref.read(repositoryProvider).checkout(lines, _method, customerId: _customer?.id);
    ref.read(cartProvider.notifier).clear();
    if (!mounted) return;
    Navigator.pop(context);
    showLumoSnack(context, 'Venta #${sale.number.toString().padLeft(4, '0')} registrada · ${soles(sale.totalCents)}');
  }

  @override
  Widget build(BuildContext context) {
    final lines = ref.watch(cartLinesProvider);
    final total = lines.fold<int>(0, (s, l) => s + l.subtotalCents);
    final received = parseCents(_received.text);
    final change = received == null ? null : received - total;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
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
                  selectedColor: m == PayMethod.fiado ? LumoColors.brand : LumoColors.ink,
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
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Recibí (opcional)', prefixText: 'S/ '),
            ),
            if (change != null) ...[
              const SizedBox(height: 8),
              Text(
                change >= 0 ? 'Vuelto: ${soles(change)}' : 'Faltan ${soles(-change)}',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: change >= 0 ? LumoColors.successInk : LumoColors.dangerInk,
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
                      style: const TextStyle(fontWeight: FontWeight.w600, color: LumoColors.brandInk),
                    ),
                  ),
                  const Icon(LucideIcons.chevronRight, color: LumoColors.brandInk),
                ],
              ),
            ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving || lines.isEmpty ? null : () => _confirm(lines),
            child: Text(_method == PayMethod.fiado ? 'Anotar fiado' : 'Confirmar venta'),
          ),
        ],
      ),
    );
  }
}
