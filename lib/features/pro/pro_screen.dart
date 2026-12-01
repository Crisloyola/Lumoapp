import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:lucide_icons_flutter/lucide_icons_600.dart';

import '../../core/money.dart';
import '../../core/theme.dart';
import '../../data/plan.dart';
import '../../widgets/ai_mark.dart';
import '../../widgets/common.dart';

/// Planes: Gratis, Pro y Negocio, same prices and wording as the landing.
class ProScreen extends ConsumerStatefulWidget {
  const ProScreen({super.key});

  @override
  ConsumerState<ProScreen> createState() => _ProScreenState();
}

class _ProScreenState extends ConsumerState<ProScreen> {
  bool _yearly = false;
  Plan _selected = Plan.pro;

  /// Google Play Billing isn't wired yet (needs the products in Play Console and
  /// server-side verification that writes public.subscriptions). Until then the
  /// button explains it instead of pretending to charge.
  void _subscribe() {
    showLumoSnack(context, 'Muy pronto podrás suscribirte desde Google Play.');
  }

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(planProvider).value ?? Plan.free;
    final selectedIsCurrent = _selected == current;

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                children: [
                  const _Hero(),
                  const SizedBox(height: 20),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Mensual')),
                      ButtonSegment(
                        value: true,
                        label: Text('Anual · 2 meses gratis'),
                      ),
                    ],
                    selected: {_yearly},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) =>
                        setState(() => _yearly = s.first),
                  ),
                  const SizedBox(height: 16),
                  for (final plan in Plan.values) ...[
                    _PlanCard(
                      plan: plan,
                      yearly: _yearly,
                      selected: plan == _selected,
                      current: plan == current,
                      onTap: () => setState(() => _selected = plan),
                    ),
                    const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 4),
                  const Text(
                    'El pago se hace con tu cuenta de Google Play. Cancela cuando quieras en '
                    'Google Play > Pagos y suscripciones; sigues con tu plan hasta el final del periodo '
                    'y luego pasas a Gratis sin perder tus datos.',
                    style: TextStyle(
                      color: LumoColors.muted,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              decoration: const BoxDecoration(
                color: LumoColors.background,
                border: Border(top: BorderSide(color: Color(0x0F000000))),
              ),
              child: FilledButton(
                onPressed: selectedIsCurrent || _selected == Plan.free
                    ? null
                    : _subscribe,
                style: FilledButton.styleFrom(
                  backgroundColor: LumoColors.brand,
                ),
                child: Text(switch (_selected) {
                  _ when selectedIsCurrent => 'Es tu plan actual',
                  Plan.free => 'Plan Gratis',
                  Plan.pro => 'Probar ${Plan.trialDays} días gratis',
                  Plan.negocio => 'Empezar con Negocio',
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: LumoColors.brand,
            borderRadius: BorderRadius.circular(99),
          ),
          child: const Text(
            'Lumo Pro',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Vende sin límites.\nDeja que Lumo IA haga las cuentas.',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 16),
        for (final (icon, text) in const [
          (LucideIcons.infinity, 'Ventas ilimitadas, todos los días'),
          (null, 'Pregúntale a Lumo IA todo lo que quieras'),
          (LucideIcons.chartColumn, 'Reportes y exportación de tus ventas'),
          (LucideIcons.messageCircle, 'Recordatorios de fiado por WhatsApp'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: icon == null
                        ? LumoColors.aiSoft
                        : LumoColors.brandSoft,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  alignment: Alignment.center,
                  child: icon == null
                      ? const AiSpark(size: 18)
                      : Icon(icon, size: 20, color: LumoColors.brandInk),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(text, style: const TextStyle(fontSize: 15)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.yearly,
    required this.selected,
    required this.current,
    required this.onTap,
  });
  final Plan plan;
  final bool yearly;
  final bool selected;
  final bool current;
  final VoidCallback onTap;

  String get _price {
    if (!plan.isPaid) return 'S/ 0';
    return soles(
      yearly ? plan.yearlyCents : plan.monthlyCents,
    ).replaceAll('.00', '');
  }

  String get _sub {
    if (!plan.isPaid) return 'Gratis para siempre';
    if (yearly)
      return 'al año · equivale a ${soles(plan.yearlyCents ~/ 12)} al mes';
    return plan == Plan.pro
        ? 'al mes · ${Plan.trialDays} días gratis para empezar'
        : 'al mes';
  }

  @override
  Widget build(BuildContext context) {
    final featured = plan == Plan.pro;
    return Material(
      color: LumoColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: selected ? LumoColors.brand : const Color(0x14000000),
          width: selected ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    plan.label,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(width: 8),
                  if (featured)
                    const Pill(
                      'Recomendado',
                      background: LumoColors.brandSoft,
                      foreground: LumoColors.brandInk,
                    ),
                  if (current) ...[
                    const SizedBox(width: 6),
                    const Pill(
                      'Tu plan',
                      background: LumoColors.success,
                      foreground: LumoColors.successInk,
                    ),
                  ],
                  const Spacer(),
                  Icon(
                    selected ? LucideIcons600.circleCheck : LucideIcons.circle,
                    color: selected ? LumoColors.brand : LumoColors.muted,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(_price, style: amountStyle(26)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        _sub,
                        style: const TextStyle(
                          color: LumoColors.muted,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final f in planFeatures[plan]!)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        LucideIcons.check,
                        size: 20,
                        color: featured
                            ? LumoColors.brand
                            : LumoColors.successInk,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(f, style: const TextStyle(fontSize: 14)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
