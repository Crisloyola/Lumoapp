import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'floating_nav.dart';
import 'motion.dart';

/// White rounded card used across screens.
class LumoCard extends StatelessWidget {
  const LumoCard({
    super.key,
    required this.child,
    this.color = LumoColors.surface,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });
  final Widget child;
  final Color color;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Material(
      color: color,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
    return onTap == null ? card : Pressable(onTap: onTap, child: card);
  }
}

/// Small colored pill, e.g. stock status.
class Pill extends StatelessWidget {
  const Pill(
    this.text, {
    super.key,
    required this.background,
    required this.foreground,
  });
  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: foreground,
          fontFeatures: tabular,
        ),
      ),
    );
  }
}

/// Centered message for empty lists, with an optional action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    this.action,
  });
  final IconData icon;
  final String title;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: LumoColors.sand,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(icon, size: 30, color: LumoColors.muted),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              text,
              style: const TextStyle(color: LumoColors.muted, height: 1.4),
              textAlign: TextAlign.center,
            ),
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

/// Stock badge: agotado / bajo / normal.
Widget stockPill(int stock, int minStock) {
  if (stock <= 0) {
    return const Pill(
      'Agotado',
      background: LumoColors.danger,
      foreground: LumoColors.dangerInk,
    );
  }
  if (stock <= minStock) {
    return Pill(
      'Quedan $stock',
      background: LumoColors.warning,
      foreground: LumoColors.warningInk,
    );
  }
  return Pill(
    '$stock en stock',
    background: LumoColors.field,
    foreground: LumoColors.muted,
  );
}

void showLumoSnack(BuildContext context, String message) {
  final bottomPadding = MediaQuery.paddingOf(context).bottom;
  final navMargin = bottomPadding >= floatingNavSpace
      ? EdgeInsets.fromLTRB(16, 0, 16, bottomPadding + 12)
      : null;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        margin: navMargin,
      ),
    );
}
