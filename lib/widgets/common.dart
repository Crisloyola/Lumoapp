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

enum LumoNoticeType { info, success, error }

void showLumoSnack(
  BuildContext context,
  String message, {
  LumoNoticeType type = LumoNoticeType.info,
  bool aboveFloatingNav = false,
}) {
  final hasFloatingNav =
      aboveFloatingNav ||
      MediaQuery.paddingOf(context).bottom >= floatingNavSpace;
  _showLumoNotice(
    ScaffoldMessenger.of(context),
    title: message,
    type: type,
    bottomMargin: hasFloatingNav ? floatingNavSpace + 12 : 12,
  );
}

void showSuccessSnackBar(
  ScaffoldMessengerState messenger, {
  required String title,
  required String details,
}) {
  _showLumoNotice(
    messenger,
    title: title,
    details: details,
    type: LumoNoticeType.success,
    bottomMargin: floatingNavSpace + 12,
  );
}

void _showLumoNotice(
  ScaffoldMessengerState messenger, {
  required String title,
  String? details,
  required LumoNoticeType type,
  required double bottomMargin,
}) {
  final icon = switch (type) {
    LumoNoticeType.info => Icons.info_outline,
    LumoNoticeType.success => Icons.check,
    LumoNoticeType.error => Icons.error_outline,
  };
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: LumoColors.brand,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Colors.white, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: details == null
                          ? FontWeight.w600
                          : FontWeight.w700,
                    ),
                  ),
                  if (details != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      details,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
        backgroundColor: LumoColors.ink,
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        margin: EdgeInsets.fromLTRB(16, 0, 16, bottomMargin),
      ),
    );
}
