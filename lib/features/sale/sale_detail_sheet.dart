import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/money.dart';
import '../../core/theme.dart';
import '../../data/db.dart';
import '../../data/providers.dart';
import '../../data/repository.dart';
import '../../widgets/common.dart';

Future<void> showSaleDetailsSheet(BuildContext context, {required Sale sale}) {
  final messenger = ScaffoldMessenger.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    barrierColor: LumoColors.ink.withValues(alpha: 0.3),
    builder: (_) => DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.52,
      maxChildSize: 0.94,
      snap: true,
      snapSizes: const [0.78],
      expand: false,
      builder: (context, controller) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: Material(
          color: LumoColors.background,
          child: _SaleDetails(
            sale: sale,
            scrollController: controller,
            messenger: messenger,
          ),
        ),
      ),
    ),
  );
}

class _SaleDetails extends ConsumerStatefulWidget {
  const _SaleDetails({
    required this.sale,
    required this.scrollController,
    required this.messenger,
  });

  final Sale sale;
  final ScrollController scrollController;
  final ScaffoldMessengerState messenger;

  @override
  ConsumerState<_SaleDetails> createState() => _SaleDetailsState();
}

class _SaleDetailsState extends ConsumerState<_SaleDetails> {
  late Future<_SaleDetailsData> _details;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _details = _loadDetails();
  }

  Future<_SaleDetailsData> _loadDetails() async {
    final repository = ref.read(repositoryProvider);
    final items = await repository.saleItems(widget.sale.id);
    final customerId = widget.sale.customerId;
    final customer = customerId == null
        ? null
        : await repository.customerById(customerId);
    return _SaleDetailsData(items: items, customer: customer);
  }

  Future<void> _deleteSale() async {
    final sale = widget.sale;
    final number = sale.number.toString().padLeft(4, '0');
    final isCredit = sale.method == PayMethod.fiado;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('¿Eliminar venta #$number?'),
        content: Text(
          isCredit
              ? 'Se quitará de tus ventas y fiados, y los productos volverán al inventario. Los pagos registrados del cliente se conservarán.'
              : 'Se quitará de tus ventas y los productos volverán al inventario. Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: LumoColors.dangerInk,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deleting = true);
    try {
      await ref.read(repositoryProvider).deleteSale(sale.id);
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      showSuccessSnackBar(
        widget.messenger,
        title: 'Venta eliminada',
        details: 'Inventario actualizado',
      );
    } on StateError {
      if (!mounted) return;
      setState(() => _deleting = false);
      showLumoSnack(
        context,
        'Esta venta ya fue eliminada.',
        type: LumoNoticeType.error,
        aboveFloatingNav: true,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _deleting = false);
      showLumoSnack(
        context,
        'No se pudo eliminar la venta: $error',
        type: LumoNoticeType.error,
        aboveFloatingNav: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_SaleDetailsData>(
      future: _details,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _message(
            icon: Icons.error_outline,
            text: 'No se pudo cargar el detalle de la venta.',
            action: TextButton(
              onPressed: () => setState(() => _details = _loadDetails()),
              child: const Text('Intentar de nuevo'),
            ),
          );
        }
        if (!snapshot.hasData) {
          return _message(
            icon: Icons.receipt_long_outlined,
            text: 'Cargando detalle…',
            action: const CircularProgressIndicator(),
          );
        }
        return _saleContent(snapshot.data!);
      },
    );
  }

  Widget _message({
    required IconData icon,
    required String text,
    required Widget action,
  }) {
    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        const _SheetHandle(),
        const SizedBox(height: 32),
        Icon(icon, size: 34, color: LumoColors.muted),
        const SizedBox(height: 12),
        Text(text, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Center(child: action),
      ],
    );
  }

  Widget _saleContent(_SaleDetailsData details) {
    final sale = widget.sale;
    final date = DateFormat('EEEE, d MMMM · HH:mm').format(sale.createdAt);

    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        const _SheetHandle(),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Venta #${sale.number.toString().padLeft(4, '0')}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 3),
                  Text(date, style: const TextStyle(color: LumoColors.muted)),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Cerrar',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: LumoColors.surface,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'TOTAL DE LA VENTA',
                style: TextStyle(
                  color: LumoColors.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 4),
              Text(soles(sale.totalCents), style: amountStyle(32)),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(
                    Icons.payments_outlined,
                    size: 18,
                    color: LumoColors.ai,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    sale.method.label,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              if (details.customer != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.person_outline,
                      size: 18,
                      color: LumoColors.muted,
                    ),
                    const SizedBox(width: 8),
                    Text(details.customer!.name),
                  ],
                ),
              ] else if (sale.customerId != null) ...[
                const SizedBox(height: 8),
                const Row(
                  children: [
                    Icon(
                      Icons.person_outline,
                      size: 18,
                      color: LumoColors.muted,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Cliente no disponible',
                      style: TextStyle(color: LumoColors.muted),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'Productos (${details.items.length})',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (details.items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'No se encontraron productos guardados para esta venta.',
              style: TextStyle(color: LumoColors.muted),
            ),
          )
        else
          for (final item in details.items) _SaleItemRow(item: item),
        const Divider(height: 24),
        _AmountRow(label: 'Total cobrado', amount: sale.totalCents),
        const SizedBox(height: 8),
        _AmountRow(
          label: 'Ganancia estimada',
          amount: sale.profitCents,
          muted: true,
        ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: _deleting ? null : _deleteSale,
          style: OutlinedButton.styleFrom(
            foregroundColor: LumoColors.dangerInk,
            side: BorderSide(
              color: LumoColors.dangerInk.withValues(alpha: 0.3),
            ),
          ),
          icon: _deleting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.delete_outline),
          label: Text(_deleting ? 'Eliminando…' : 'Eliminar venta'),
        ),
      ],
    );
  }
}

class _SaleDetailsData {
  const _SaleDetailsData({required this.items, required this.customer});

  final List<SaleItem> items;
  final Customer? customer;
}

class _SaleItemRow extends StatelessWidget {
  const _SaleItemRow({required this.item});

  final SaleItem item;

  @override
  Widget build(BuildContext context) {
    final itemTotal = item.priceCents * item.quantity;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.productName,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.quantity} × ${soles(item.priceCents)}',
                  style: const TextStyle(color: LumoColors.muted, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            soles(itemTotal),
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontFeatures: tabular,
            ),
          ),
        ],
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({
    required this.label,
    required this.amount,
    this.muted = false,
  });

  final String label;
  final int amount;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final color = muted ? LumoColors.muted : LumoColors.ink;
    return Row(
      children: [
        Expanded(
          child: Text(label, style: TextStyle(color: color)),
        ),
        Text(
          soles(amount),
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w600,
            fontFeatures: tabular,
          ),
        ),
      ],
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: LumoColors.muted.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(99),
        ),
      ),
    );
  }
}
