import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/money.dart';
import '../../core/theme.dart';
import '../../data/db.dart';
import '../../data/providers.dart';
import '../../widgets/common.dart';
import 'checkout_sheet.dart';

class SaleScreen extends ConsumerStatefulWidget {
  const SaleScreen({super.key});

  @override
  ConsumerState<SaleScreen> createState() => _SaleScreenState();
}

class _SaleScreenState extends ConsumerState<SaleScreen> {
  String _query = '';
  String _category = 'Todos';

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(productsProvider);
    final cart = ref.watch(cartProvider);
    final lines = ref.watch(cartLinesProvider);
    final total = lines.fold<int>(0, (s, l) => s + l.subtotalCents);
    final units = lines.fold<int>(0, (s, l) => s + l.quantity);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nueva venta'),
        actions: [
          if (cart.isNotEmpty)
            TextButton(
              onPressed: ref.read(cartProvider.notifier).clear,
              child: const Text('Vaciar'),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: products.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (all) {
            if (all.isEmpty) {
              return EmptyState(
                icon: LucideIcons.package,
                title: 'Primero agrega tus productos',
                text: 'Con tus productos y precios podrás vender con un toque.',
                action: FilledButton(
                  onPressed: () => context.go('/productos'),
                  child: const Text('Ir a Productos'),
                ),
              );
            }
            final categories = [
              'Todos',
              ...{for (final p in all) p.category},
            ];
            final q = _query.toLowerCase();
            final visible = all
                .where(
                  (p) =>
                      (_category == 'Todos' || p.category == _category) &&
                      (q.isEmpty || p.name.toLowerCase().contains(q)),
                )
                .toList();

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    decoration: const InputDecoration(
                      hintText: 'Buscar producto',
                      prefixIcon: Icon(LucideIcons.search),
                    ),
                  ),
                ),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (final c in categories)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(c),
                            selected: _category == c,
                            onSelected: (_) => setState(() => _category = c),
                            showCheckmark: false,
                            selectedColor: LumoColors.ink,
                            labelStyle: TextStyle(
                              color: _category == c
                                  ? Colors.white
                                  : LumoColors.ink,
                            ),
                            side: BorderSide.none,
                            backgroundColor: LumoColors.surface,
                            shape: const StadiumBorder(),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 200,
                          mainAxisExtent: 104,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                        ),
                    itemCount: visible.length,
                    itemBuilder: (_, i) => _ProductTile(
                      product: visible[i],
                      quantity: cart[visible[i].id] ?? 0,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
      bottomNavigationBar: lines.isEmpty
          ? null
          : SafeArea(
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                decoration: BoxDecoration(
                  color: LumoColors.surface,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1F17120F),
                      blurRadius: 28,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Text(
                          '$units ${units == 1 ? 'producto' : 'productos'}',
                          style: const TextStyle(color: LumoColors.muted),
                        ),
                        const Spacer(),
                        Text(soles(total), style: amountStyle(24)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: () => showCheckoutSheet(context),
                      child: Text('Cobrar ${soles(total)}'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _ProductTile extends ConsumerWidget {
  const _ProductTile({required this.product, required this.quantity});
  final Product product;
  final int quantity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = quantity > 0;
    final soldOut = product.stock <= 0;
    return Material(
      color: selected ? LumoColors.brandSoft : LumoColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: selected
            ? const BorderSide(color: LumoColors.brand, width: 1.5)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: soldOut
            ? null
            : () => ref.read(cartProvider.notifier).add(product),
        onLongPress: selected
            ? () => ref.read(cartProvider.notifier).remove(product)
            : null,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: selected ? LumoColors.brandInk : LumoColors.ink,
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  Text(
                    soles(product.priceCents),
                    style: const TextStyle(fontFeatures: tabular),
                  ),
                  const Spacer(),
                  if (selected)
                    GestureDetector(
                      onTap: () =>
                          ref.read(cartProvider.notifier).remove(product),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: LumoColors.brand,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '× $quantity',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontFeatures: tabular,
                          ),
                        ),
                      ),
                    ),
                  if (soldOut) ...[
                    if (selected) const SizedBox(width: 6),
                    const Text(
                      'Agotado',
                      style: TextStyle(
                        fontSize: 12,
                        color: LumoColors.dangerInk,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
