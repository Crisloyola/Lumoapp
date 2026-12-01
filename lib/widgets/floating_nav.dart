import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'ai_mark.dart';
import 'motion.dart';

/// Height the floating bar takes from the bottom of the screen, including its margin.
/// Screens get it as bottom padding so nothing hides behind the bar.
const floatingNavSpace = 92.0;

typedef NavItem = ({IconData icon, IconData selectedIcon, String label});

/// Floating pill bar: two tabs, the Lumo IA button in the middle, two tabs.
class FloatingNav extends StatelessWidget {
  const FloatingNav({
    super.key,
    required this.items,
    required this.index,
    required this.onSelect,
    required this.onAi,
  }) : assert(items.length == 4);

  final List<NavItem> items;
  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback onAi;

  @override
  Widget build(BuildContext context) {
    Widget tab(int i) => Expanded(
      child: _Tab(
        item: items[i],
        selected: i == index,
        onTap: () => onSelect(i),
      ),
    );

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Container(
          height: 68,
          decoration: BoxDecoration(
            color: LumoColors.surface,
            borderRadius: BorderRadius.circular(28),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1A17120F),
                blurRadius: 30,
                offset: Offset(0, 12),
              ),
              BoxShadow(
                color: Color(0x0D17120F),
                blurRadius: 4,
                offset: Offset(0, 1),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            children: [
              tab(0),
              tab(1),
              _AiButton(onTap: onAi),
              tab(2),
              tab(3),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.item, required this.selected, required this.onTap});
  final NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? LumoColors.brandInk : LumoColors.muted;
    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      child: Pressable(
        onTap: onTap,
        scale: 0.9,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            tapFeedback();
            onTap();
          },
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: Motion.medium,
                curve: Motion.curve,
                width: selected ? 52 : 36,
                height: 30,
                decoration: BoxDecoration(
                  color: selected ? LumoColors.brandSoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: AnimatedSwitcher(
                  duration: Motion.fast,
                  transitionBuilder: (c, a) =>
                      ScaleTransition(scale: a, child: c),
                  child: Icon(
                    selected ? item.selectedIcon : item.icon,
                    key: ValueKey(selected),
                    size: 22,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: Motion.fast,
                style: TextStyle(
                  fontFamily: LumoFonts.text,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
                child: Text(item.label, maxLines: 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The raised Lumo IA button with a slow glowing halo.
class _AiButton extends StatefulWidget {
  const _AiButton({required this.onTap});
  final VoidCallback onTap;

  @override
  State<_AiButton> createState() => _AiButtonState();
}

class _AiButtonState extends State<_AiButton>
    with SingleTickerProviderStateMixin {
  late final _glow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      label: 'Lumo IA',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Pressable(
          onTap: widget.onTap,
          scale: 0.9,
          child: GestureDetector(
            onTap: () {
              tapFeedback();
              widget.onTap();
            },
            child: AnimatedBuilder(
              animation: _glow,
              builder: (context, child) {
                final t = reduceMotion
                    ? 0.5
                    : Curves.easeInOut.transform(_glow.value);
                return DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: LumoColors.ai.withValues(alpha: 0.25 + 0.25 * t),
                        blurRadius: 14 + 10 * t,
                        spreadRadius: 1 + 2 * t,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: child,
                );
              },
              child: Container(
                width: 54,
                height: 54,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF9A7BFF),
                      Color(0xFF6A4DFF),
                      Color(0xFFB04DFF),
                    ],
                    stops: [0, 0.55, 1],
                  ),
                ),
                child: const AiSpark(size: 26, color: Colors.white),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
