import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/money.dart';
import '../../core/theme.dart';
import '../../data/plan.dart';
import '../../data/providers.dart';
import '../../data/repository.dart';
import '../../data/sync_controller.dart';
import '../ai/ai_screen.dart';
import '../account/account_screen.dart';
import '../../widgets/ai_mark.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../sale/sale_detail_sheet.dart';

/// Height of the header's plan pill and account avatar, so they match.
const _headerChipSize = 32.0;

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider).value;
    final week = ref.watch(last7DaysProvider).value ?? List.filled(7, 0);
    final alerts = ref.watch(stockAlertsProvider);
    final sales = ref.watch(recentSalesProvider).value ?? const [];
    final date = DateFormat("EEEE, d 'de' MMMM").format(DateTime.now());

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Text(
              toBeginningOfSentenceCase(date),
              style: const TextStyle(color: LumoColors.muted),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Expanded(
                  child: Text(
                    businessName(ref.watch(authUserProvider).value) ?? 'Hola',
                    style: Theme.of(context).textTheme.headlineMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const _PlanChip(),
                const _AccountButton(),
              ],
            ),
            const SizedBox(height: 16),
            FadeSlideIn(
              delay: FadeSlideIn.step(1),
              child: _TodayCard(
                today: today,
                week: week,
                onTap: () => context.push('/cierre'),
              ),
            ),
            const SizedBox(height: 12),
            FadeSlideIn(delay: FadeSlideIn.step(2), child: const _AiCard()),
            const SizedBox(height: 12),
            FadeSlideIn(
              delay: FadeSlideIn.step(3),
              child: const _FreeLimitBanner(),
            ),
            if (alerts.isNotEmpty) ...[
              LumoCard(
                color: LumoColors.warning,
                onTap: () => context.go('/productos'),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.package,
                      color: LumoColors.warningInk,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            alerts.length == 1
                                ? 'Por reponer'
                                : '${alerts.length} productos por reponer',
                            style: const TextStyle(
                              color: LumoColors.warningInk,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          // The most urgent one, with the day it runs out.
                          Text(
                            alerts.first.text(DateTime.now()),
                            style: const TextStyle(
                              color: LumoColors.warningInk,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      LucideIcons.chevronRight,
                      color: LumoColors.warningInk,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            FilledButton.icon(
              onPressed: () => context.go('/vender'),
              icon: const Icon(LucideIcons.plus),
              label: const Text('Nueva venta'),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Últimas ventas',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => context.push('/reportes'),
                  icon: const Icon(LucideIcons.chartColumn, size: 18),
                  label: const Text('Mi semana'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (sales.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'Aún no hay ventas. Tu primera venta aparecerá aquí.',
                  style: TextStyle(color: LumoColors.muted),
                  textAlign: TextAlign.center,
                ),
              )
            else
              for (final s in sales.take(10))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: LumoCard(
                    onTap: () => showSaleDetailsSheet(context, sale: s),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Venta #${s.number.toString().padLeft(4, '0')}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${s.method.label} · ${DateFormat.Hm().format(s.createdAt)}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: LumoColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              soles(s.totalCents),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontFeatures: tabular,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(
                              Icons.chevron_right,
                              color: LumoColors.muted,
                              size: 20,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.today,
    required this.week,
    required this.onTap,
  });
  final TodaySummary? today;
  final List<int> week;

  /// Opens the Cierre del día.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Material(
        color: LumoColors.ink,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(20), child: _content()),
        ),
      ),
    );
  }

  Widget _content() {
    final max = week.fold<int>(1, (m, v) => v > m ? v : m);
    final days = List.generate(
      7,
      (i) => DateTime.now().subtract(Duration(days: 6 - i)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Ventas de hoy',
                style: TextStyle(color: Colors.white60),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(10, 4, 6, 4),
              decoration: BoxDecoration(
                color: Colors.white12,
                borderRadius: BorderRadius.circular(99),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Cierre del día',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Icon(LucideIcons.chevronRight, size: 16, color: Colors.white),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        CountUpSoles(
          today?.totalCents ?? 0,
          style: amountStyle(34, color: Colors.white),
        ),
        const SizedBox(height: 4),
        Text(
          '${today?.count ?? 0} ${today?.count == 1 ? 'venta' : 'ventas'} · ganancia ${soles(today?.profitCents ?? 0)}',
          style: const TextStyle(color: LumoColors.sun, fontFeatures: tabular),
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 72, // 48 bar (spring overshoot) + 6 gap + day letter
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: 4 + 40 * week[i] / max),
                          duration:
                              Motion.slow + Duration(milliseconds: 50 * i),
                          curve: Motion.spring,
                          builder: (_, h, _) => Container(
                            height: h.clamp(0, 48),
                            decoration: BoxDecoration(
                              color: i == 6 ? LumoColors.brand : Colors.white24,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          DateFormat.E()
                              .format(days[i])
                              .substring(0, 1)
                              .toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Account avatar (the business's initial) that opens Cuenta. The dot in the
/// corner keeps the backup status in sight: green synced, grey syncing, orange
/// not synced.
class _AccountButton extends ConsumerWidget {
  const _AccountButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authUserProvider).value;
    final sync = ref.watch(syncProvider);
    final (dot, status) = switch ((user, sync)) {
      (null, _) => (LumoColors.muted, 'sin respaldo'),
      (_, SyncState(running: true)) => (LumoColors.muted, 'sincronizando'),
      (_, SyncState(error: != null)) => (LumoColors.sun, 'sin sincronizar'),
      _ => (const Color(0xFF22A55B), 'respaldado'),
    };
    final name = businessName(user) ?? user?.email ?? '';
    final initial = name.isEmpty ? '?' : name.characters.first.toUpperCase();

    return Tooltip(
      message: 'Cuenta · $status',
      child: Pressable(
        onTap: () => context.push('/cuenta'),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => context.push('/cuenta'),
          // Drawn as small as the plan pill; the padding keeps it easy to tap.
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 0, 6),
            child: SizedBox.square(
              dimension: _headerChipSize,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: LumoColors.ink,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      initial,
                      style: const TextStyle(
                        fontFamily: LumoFonts.display,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Positioned(
                    right: -1,
                    bottom: -1,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: dot,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: LumoColors.background,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small tip computed on the phone; refreshes when sales or products change.
final _tipProvider = FutureProvider<String?>((ref) {
  ref.watch(recentSalesProvider);
  ref.watch(productsProvider);
  return ref.watch(repositoryProvider).localTip();
});

/// "Pro" pill for paying users, "Pasar a Pro" invite for everyone else.
class _PlanChip extends ConsumerWidget {
  const _PlanChip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(planProvider).value ?? Plan.free;
    final paid = plan.isPaid;
    return Material(
      color: paid ? LumoColors.brand : LumoColors.brandSoft,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => context.push('/pro'),
        child: Container(
          height: _headerChipSize,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Center(
            widthFactor: 1,
            child: Text(
              paid ? plan.label : 'Pasar a Pro',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: paid ? Colors.white : LumoColors.brandInk,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Entry to Lumo IA, with a tip worked out on the phone (free, works offline).
class _AiCard extends ConsumerStatefulWidget {
  const _AiCard();

  @override
  ConsumerState<_AiCard> createState() => _AiCardState();
}

class _AiCardState extends ConsumerState<_AiCard>
    with SingleTickerProviderStateMixin {
  late final _glow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tip = ref.watch(_tipProvider).value;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: _glow,
      builder: (context, _) {
        final t = reduceMotion ? 0.5 : _glow.value;
        return Pressable(
          onTap: () => showLumoAiSheet(context),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => showLumoAiSheet(context),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color.lerp(
                        LumoColors.aiSoft,
                        Colors.white,
                        0.18 + 0.08 * t,
                      )!,
                      Color.lerp(
                        LumoColors.aiSoft,
                        const Color(0xFFDCD2FF),
                        0.2 + 0.08 * t,
                      )!,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: LumoColors.ai.withValues(alpha: 0.14 + 0.08 * t),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: LumoColors.ai.withValues(alpha: 0.08 + 0.09 * t),
                      blurRadius: 16 + 8 * t,
                      spreadRadius: 1 + t,
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const AiMark(size: 42),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Lumo IA',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: LumoColors.aiInk,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            tip ??
                                'Ideas para vender más, ordenar tu stock y cobrar tus fiados.',
                            style: const TextStyle(
                              color: LumoColors.aiInk,
                              fontSize: 14,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.72),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        LucideIcons.chevronRight,
                        size: 19,
                        color: LumoColors.aiInk,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Shown on the Gratis plan from 80% of the monthly sales, before the limit
/// stops new sales (checkout enforces it), so it never comes as a surprise.
class _FreeLimitBanner extends ConsumerWidget {
  const _FreeLimitBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(planProvider).value ?? Plan.free;
    final count = ref.watch(salesThisMonthProvider).value ?? 0;
    const limit = Plan.freeMonthlySales;
    if (plan.isPaid || count < limit * 0.8) return const SizedBox.shrink();

    final over = count >= limit;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: LumoCard(
        color: over ? LumoColors.brandSoft : LumoColors.surface,
        onTap: () => context.push('/pro'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              over
                  ? 'Llegaste a las $limit ventas del plan Gratis'
                  : 'Llevas $count de $limit ventas este mes',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: LumoColors.brandInk,
              ),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: (count / limit).clamp(0, 1),
                minHeight: 8,
                color: LumoColors.brand,
                backgroundColor: LumoColors.sand,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              over
                  ? 'No puedes registrar más ventas hasta el 1 del próximo mes. '
                        'Con Pro vendes sin límite.'
                  : 'Al llegar a $limit no podrás registrar más ventas este mes. '
                        'Con Pro vendes sin límite.',
              style: const TextStyle(color: LumoColors.muted, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}
