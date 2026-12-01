import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/money.dart';
import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../data/stock_forecast.dart';
import '../../widgets/common.dart';
import 'product_form.dart';

class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(productsProvider);
    final sold = ref.watch(unitsSoldProvider).value ?? const <String, int>{};
    final today = DateTime.now();

    return Scaffold(
      appBar: AppBar(title: const Text('Productos')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'nuevo-producto',
        onPressed: () => showProductForm(context),
        icon: const Icon(LucideIcons.plus),
        label: const Text('Producto'),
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
                title: 'Aún no tienes productos',
                text: 'Agrega lo que vendes con su precio y stock. Cada venta descontará el inventario sola.',
                action: Column(
                  children: [
                    FilledButton(onPressed: () => showProductForm(context), child: const Text('Agregar producto')),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () => ref.read(repositoryProvider).seedExampleProducts(),
                      child: const Text('Cargar productos de ejemplo'),
                    ),
                  ],
                ),
              );
            }
            final q = _query.toLowerCase();
            final visible = all.where((p) => q.isEmpty || p.name.toLowerCase().contains(q)).toList();
            final stockValue = all.fold<int>(0, (s, p) => s + (p.stock > 0 ? p.stock * p.costCents : 0));

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
              children: [
                TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(hintText: 'Buscar producto', prefixIcon: Icon(LucideIcons.search)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                  child: Text(
                    '${all.length} productos · inventario valorizado en ${soles(stockValue)}',
                    style: const TextStyle(color: LumoColors.muted, fontSize: 14),
                  ),
                ),
                for (final p in visible)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: LumoCard(
                      onTap: () => showProductForm(context, product: p),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                                const SizedBox(height: 2),
                                Text(
                                  '${p.category} · ${soles(p.priceCents)}',
                                  style: const TextStyle(color: LumoColors.muted, fontSize: 14, fontFeatures: tabular),
                                ),
                                if (p.stock > 0)
                                  if (soonRunOut(p, sold[p.id] ?? 0, today) case final day?)
                                    Text(
                                      'Se agota ${runOutLabel(day, today)} al ritmo que vendes',
                                      style: const TextStyle(
                                        color: LumoColors.warningInk,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                              ],
                            ),
                          ),
                          stockPill(p.stock, p.minStock),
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
