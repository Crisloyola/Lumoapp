import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../core/theme.dart';
import '../../data/db.dart';
import '../../data/providers.dart';
import '../../widgets/common.dart';

Future<void> showProductForm(BuildContext context, {Product? product}) {
  return showModalBottomSheet(
    useRootNavigator:
        true, // open above the floating nav bar, not inside the tab

    context: context,
    isScrollControlled: true,
    builder: (_) => _ProductForm(product: product),
  );
}

class _ProductForm extends ConsumerStatefulWidget {
  const _ProductForm({this.product});
  final Product? product;

  @override
  ConsumerState<_ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends ConsumerState<_ProductForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.product?.name);
  late final _category = TextEditingController(
    text: widget.product?.category ?? 'General',
  );
  late final _price = TextEditingController(
    text: widget.product == null
        ? ''
        : centsToInput(widget.product!.priceCents),
  );
  late final _cost = TextEditingController(
    text: widget.product == null ? '' : centsToInput(widget.product!.costCents),
  );
  late final _stock = TextEditingController(
    text: widget.product?.stock.toString() ?? '',
  );
  late final _minStock = TextEditingController(
    text: (widget.product?.minStock ?? 5).toString(),
  );

  @override
  void dispose() {
    for (final c in [_name, _category, _price, _cost, _stock, _minStock]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    await ref
        .read(repositoryProvider)
        .saveProduct(
          id: widget.product?.id,
          name: _name.text.trim(),
          category: _category.text.trim().isEmpty
              ? 'General'
              : _category.text.trim(),
          priceCents: parseCents(_price.text)!,
          costCents: parseCents(_cost.text) ?? 0,
          stock: int.tryParse(_stock.text) ?? 0,
          minStock: int.tryParse(_minStock.text) ?? 5,
        );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Eliminar producto?'),
        content: Text(
          '${widget.product!.name} dejará de aparecer al vender. Tus ventas pasadas no cambian.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(repositoryProvider).deleteProduct(widget.product!.id);
    if (mounted) {
      Navigator.pop(context);
      showLumoSnack(
        context,
        'Producto eliminado',
        type: LumoNoticeType.success,
        aboveFloatingNav: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.product != null;
    final price = parseCents(_price.text);
    final cost = parseCents(_cost.text);
    final margin = price != null && cost != null && price > 0
        ? price - cost
        : null;
    final digits = [FilteringTextInputFormatter.digitsOnly];
    const money = TextInputType.numberWithOptions(decimal: true);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                editing ? 'Editar producto' : 'Nuevo producto',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                autofocus: !editing,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Nombre',
                  hintText: 'Ej. Gaseosa 500 ml',
                ),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Escribe el nombre' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _category,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Categoría',
                  hintText: 'Bebidas, Abarrotes…',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _price,
                      keyboardType: money,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Precio de venta',
                        prefixText: 'S/ ',
                      ),
                      validator: (v) => (parseCents(v ?? '') ?? 0) <= 0
                          ? 'Precio no válido'
                          : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _cost,
                      keyboardType: money,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Costo',
                        prefixText: 'S/ ',
                      ),
                    ),
                  ),
                ],
              ),
              if (margin != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8, left: 4),
                  child: Text(
                    margin >= 0
                        ? 'Ganas ${soles(margin)} por unidad'
                        : 'Pierdes ${soles(-margin)} por unidad',
                    style: TextStyle(
                      color: margin >= 0
                          ? LumoColors.successInk
                          : LumoColors.dangerInk,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _stock,
                      keyboardType: TextInputType.number,
                      inputFormatters: digits,
                      decoration: const InputDecoration(
                        labelText: 'Stock actual',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _minStock,
                      keyboardType: TextInputType.number,
                      inputFormatters: digits,
                      decoration: const InputDecoration(
                        labelText: 'Avisarme con',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _save,
                child: Text(editing ? 'Guardar cambios' : 'Agregar producto'),
              ),
              if (editing) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _delete,
                  style: TextButton.styleFrom(
                    foregroundColor: LumoColors.dangerInk,
                  ),
                  child: const Text('Eliminar producto'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
