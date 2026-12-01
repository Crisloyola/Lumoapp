import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme.dart';
import '../../data/ai.dart';
import '../../data/plan.dart';
import '../../data/providers.dart';
import '../../widgets/ai_mark.dart';
import '../../widgets/motion.dart';

/// Starting points, the same four topics the landing shows.
const _suggestions = [
  (LucideIcons.package, 'Qué reponer', '¿Qué tengo que comprar esta semana?'),
  (
    LucideIcons.trendingUp,
    'Cómo voy',
    '¿Cómo me fue esta semana y qué día vendo más?',
  ),
  (
    LucideIcons.usersRound,
    'Fiados',
    '¿Quién me debe y a quién le cobro primero?',
  ),
  (LucideIcons.wallet, 'Cierre de caja', 'Hazme el cierre de caja de hoy.'),
];

void showLumoAiSheet(BuildContext context, {String? initialQuestion}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    barrierColor: LumoColors.ink.withValues(alpha: 0.3),
    builder: (_) => DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.52,
      maxChildSize: 0.94,
      snap: true,
      snapSizes: const [0.7],
      expand: false,
      builder: (context, controller) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: Material(
          color: LumoColors.background,
          child: AiScreen(
            initialQuestion: initialQuestion,
            sheetScrollController: controller,
          ),
        ),
      ),
    ),
  );
}

class AiScreen extends ConsumerStatefulWidget {
  const AiScreen({super.key, this.initialQuestion, this.sheetScrollController});
  final String? initialQuestion;
  final ScrollController? sheetScrollController;

  @override
  ConsumerState<AiScreen> createState() => _AiScreenState();
}

class _AiScreenState extends ConsumerState<AiScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _turns = <AiTurn>[];
  bool _thinking = false;
  AiException? _error;
  int? _used;
  int? _limit;

  @override
  void initState() {
    super.initState();
    if (widget.initialQuestion != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _ask(widget.initialQuestion!),
      );
    }
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _ask(String question) async {
    final q = question.trim();
    if (q.isEmpty || _thinking) return;
    final history = List.of(_turns);
    setState(() {
      _turns.add(AiTurn.user(q));
      _thinking = true;
      _error = null;
      _input.clear();
    });
    _scrollToEnd();
    try {
      final answer = await LumoAi(
        ref.read(repositoryProvider),
      ).ask(q, history: history);
      setState(() {
        _turns.add(AiTurn.assistant(answer.text));
        _used = answer.used;
        _limit = answer.limit;
      });
    } on AiException catch (e) {
      setState(() {
        _error = e;
        if (e.kind == 'limit') {
          _used = e.used;
          _limit = e.limit;
        }
      });
    } finally {
      if (mounted) setState(() => _thinking = false);
      _scrollToEnd();
    }
  }

  /// The failed question is still the last turn; ask it again without duplicating it.
  void _retry() {
    final last = _turns.removeLast();
    _ask(last.text);
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final controller = widget.sheetScrollController ?? _scroll;
      if (controller.hasClients) {
        controller.animateTo(
          controller.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final planState = ref.watch(planProvider);
    final plan = planState.value ?? Plan.free;
    final showQuota = planState.hasValue && !plan.isPaid;
    final left = _limit == null || _used == null
        ? null
        : (_limit! - _used!).clamp(0, _limit!);

    final conversation = Expanded(
      child: _turns.isEmpty
          ? _Welcome(onPick: _ask, controller: widget.sheetScrollController)
          : ListView(
              controller: widget.sheetScrollController ?? _scroll,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                for (final (i, t) in _turns.indexed)
                  FadeSlideIn(
                    key: ValueKey(i),
                    child: _Bubble(turn: t),
                  ),
                if (_thinking) const FadeSlideIn(child: _Thinking()),
                if (_error != null) _ErrorCard(error: _error!, onRetry: _retry),
              ],
            ),
    );
    final composer = _Composer(
      controller: _input,
      enabled: !_thinking,
      onSend: () => _ask(_input.text),
    );

    if (widget.sheetScrollController != null) {
      return Column(
        children: [
          _SheetHeader(left: left, showQuota: showQuota),
          Expanded(
            child: SafeArea(
              top: false,
              bottom: false,
              child: Column(children: [conversation, composer]),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Row(
          children: [AiMark(size: 30), SizedBox(width: 10), Text('Lumo IA')],
        ),
        actions: [
          if (showQuota)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: _QuotaChip(left: left),
            ),
        ],
      ),
      body: SafeArea(child: Column(children: [conversation, composer])),
    );
  }
}

class _SheetHeader extends StatelessWidget {
  const _SheetHeader({required this.left, required this.showQuota});
  final int? left;
  final bool showQuota;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 4,
          margin: const EdgeInsets.only(top: 10),
          decoration: BoxDecoration(
            color: LumoColors.muted.withValues(alpha: 0.32),
            borderRadius: BorderRadius.circular(99),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 8, 8),
          child: Row(
            children: [
              const AiMark(size: 36),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Lumo IA',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Ideas claras para tu negocio',
                      style: TextStyle(fontSize: 12, color: LumoColors.muted),
                    ),
                  ],
                ),
              ),
              if (showQuota) _QuotaChip(left: left),
              IconButton(
                tooltip: 'Cerrar',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(LucideIcons.x, size: 20),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuotaChip extends StatelessWidget {
  const _QuotaChip({required this.left});
  final int? left;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: LumoColors.aiSoft,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => context.push('/pro'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(
            left == null
                ? '${Plan.freeMonthlyAi} al mes'
                : '$left ${left == 1 ? 'pregunta' : 'preguntas'}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: LumoColors.aiInk,
            ),
          ),
        ),
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.onPick, this.controller});
  final ValueChanged<String> onPick;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      children: [
        Text(
          '¿Qué quieres saber\nde tu negocio?',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        const Text(
          'Leo tus ventas, tu stock y tus fiados, y te respondo en simple.',
          style: TextStyle(color: LumoColors.muted, fontSize: 15, height: 1.4),
        ),
        const SizedBox(height: 20),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.25,
          children: [
            for (final (icon, label, question) in _suggestions)
              Material(
                color: LumoColors.surface,
                borderRadius: BorderRadius.circular(20),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onPick(question),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: LumoColors.aiSoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(icon, color: LumoColors.ai),
                        ),
                        const Spacer(),
                        Text(
                          label,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        const Text(
          'Lumo IA necesita internet y puede equivocarse. Revisa los números antes de decidir.',
          style: TextStyle(color: LumoColors.muted, fontSize: 13, height: 1.4),
        ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.turn});
  final AiTurn turn;

  @override
  Widget build(BuildContext context) {
    final mine = turn.fromUser;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(
          bottom: 10,
          left: mine ? 48 : 0,
          right: mine ? 0 : 24,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: mine ? LumoColors.ink : LumoColors.aiSoft,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(mine ? 20 : 6),
            bottomRight: Radius.circular(mine ? 6 : 20),
          ),
        ),
        child: mine
            ? Text(
                turn.text,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  height: 1.4,
                ),
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 3),
                    child: AiSpark(size: 16),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: SelectableText(
                      turn.text,
                      style: const TextStyle(
                        color: LumoColors.aiInk,
                        fontSize: 15,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Three violet dots bouncing in turn while Lumo IA answers.
class _Thinking extends StatefulWidget {
  const _Thinking();

  @override
  State<_Thinking> createState() => _ThinkingState();
}

class _ThinkingState extends State<_Thinking>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: const BoxDecoration(
          color: LumoColors.aiSoft,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomRight: Radius.circular(20),
            bottomLeft: Radius.circular(6),
          ),
        ),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++)
                Builder(
                  builder: (context) {
                    // Each dot peaks a third of a cycle after the previous one.
                    final phase = ((_c.value - i * 0.18) % 1.0);
                    final lift = phase < 0.4
                        ? Curves.easeOut.transform(
                            1 - (phase - 0.2).abs() / 0.2,
                          )
                        : 0.0;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Transform.translate(
                        offset: Offset(0, -5 * lift.clamp(0.0, 1.0)),
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: LumoColors.ai.withValues(
                              alpha: 0.45 + 0.55 * lift.clamp(0.0, 1.0),
                            ),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.error, required this.onRetry});
  final AiException error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final limit = error.kind == 'limit';
    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: limit ? LumoColors.surface : LumoColors.warning,
        borderRadius: BorderRadius.circular(20),
        border: limit
            ? Border.all(color: LumoColors.ai.withValues(alpha: 0.3))
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            error.message,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: limit ? LumoColors.ink : LumoColors.warningInk,
            ),
          ),
          if (limit) ...[
            const SizedBox(height: 4),
            const Text(
              'Con Pro le preguntas a Lumo IA todo lo que quieras.',
              style: TextStyle(color: LumoColors.muted, fontSize: 14),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => context.push('/pro'),
              child: const Text('Ver Lumo Pro'),
            ),
          ] else
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: onRetry,
                child: const Text('Reintentar'),
              ),
            ),
        ],
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.enabled,
    required this.onSend,
  });
  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: const BoxDecoration(
        color: LumoColors.background,
        border: Border(top: BorderSide(color: Color(0x0F000000))),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              enabled: enabled,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              style: const TextStyle(fontSize: 15),
              decoration: const InputDecoration(
                hintText: 'Pregúntale a Lumo IA…',
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            tooltip: 'Enviar',
            onPressed: enabled ? onSend : null,
            style: IconButton.styleFrom(
              backgroundColor: LumoColors.ai,
              minimumSize: const Size(52, 52),
            ),
            icon: const Icon(LucideIcons.arrowUp, color: Colors.white),
          ),
        ],
      ),
    );
  }
}
