import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/money.dart';
import '../../core/theme.dart';
import '../../data/db.dart';
import '../../data/providers.dart';

/// Pick an existing customer or create one. Returns null if dismissed.
Future<Customer?> pickCustomer(BuildContext context) {
  return showModalBottomSheet<Customer>(
    useRootNavigator: true, // open above the floating nav bar, not inside the tab
    context: context,
    isScrollControlled: true,
    builder: (_) => const _Picker(),
  );
}

/// Form to create a customer. Returns the new customer.
Future<Customer?> showNewCustomerForm(BuildContext context, {String initialName = ''}) {
  return showModalBottomSheet<Customer>(
    useRootNavigator: true, // open above the floating nav bar, not inside the tab

    context: context,
    isScrollControlled: true,
    builder: (_) => _NewCustomer(initialName: initialName),
  );
}

class _Picker extends ConsumerStatefulWidget {
  const _Picker();

  @override
  ConsumerState<_Picker> createState() => _PickerState();
}

class _PickerState extends ConsumerState<_Picker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final customers = ref.watch(customerBalancesProvider).value ?? const [];
    final q = _query.toLowerCase();
    final visible = customers.where((c) => c.customer.name.toLowerCase().contains(q)).toList();

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.75,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('¿A quién le fías?', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            TextField(
              autofocus: true,
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(hintText: 'Buscar cliente', prefixIcon: Icon(LucideIcons.search)),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                backgroundColor: LumoColors.ink,
                foregroundColor: Colors.white,
                child: Icon(LucideIcons.userPlus),
              ),
              title: Text(_query.trim().isEmpty ? 'Nuevo cliente' : 'Agregar "${_query.trim()}"'),
              onTap: () async {
                final c = await showNewCustomerForm(context, initialName: _query.trim());
                if (c != null && context.mounted) Navigator.pop(context, c);
              },
            ),
            Expanded(
              child: ListView(
                children: [
                  for (final c in visible)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: LumoColors.sand,
                        child: Text(c.customer.name.characters.first.toUpperCase()),
                      ),
                      title: Text(c.customer.name),
                      subtitle: c.balanceCents > 0 ? Text('Debe ${soles(c.balanceCents)}') : null,
                      onTap: () => Navigator.pop(context, c.customer),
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

class _NewCustomer extends ConsumerStatefulWidget {
  const _NewCustomer({required this.initialName});
  final String initialName;

  @override
  ConsumerState<_NewCustomer> createState() => _NewCustomerState();
}

class _NewCustomerState extends ConsumerState<_NewCustomer> {
  late final _name = TextEditingController(text: widget.initialName);
  final _phone = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) return setState(() => _error = 'Escribe el nombre');
    final c = await ref.read(repositoryProvider).addCustomer(name, phone: _phone.text.replaceAll(RegExp(r'\D'), ''));
    if (mounted) Navigator.pop(context, c);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Nuevo cliente', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          TextField(
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: 'Nombre', errorText: _error),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Celular (opcional)',
              prefixText: '+51 ',
              helperText: 'Para enviarle recordatorios por WhatsApp.',
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: _save, child: const Text('Guardar cliente')),
        ],
      ),
    );
  }
}
