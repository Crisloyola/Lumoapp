import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:lucide_icons_flutter/lucide_icons_600.dart';

import 'core/env.dart';
import 'core/theme.dart';
import 'data/sync_controller.dart';
import 'features/account/account_screen.dart';
import 'features/ai/ai_screen.dart';
import 'features/pro/pro_screen.dart';
import 'features/auth/auth_screen.dart';
import 'features/close/day_close_screen.dart';
import 'features/credit/credit_screen.dart';
import 'features/home/home_screen.dart';
import 'features/products/products_screen.dart';
import 'features/reports/reports_screen.dart';
import 'features/sale/sale_screen.dart';
import 'widgets/floating_nav.dart';

/// Tells the router when the session changes, so it can show or leave the login screen.
class _AuthGate extends ChangeNotifier {
  _AuthGate() {
    if (Env.hasSupabase) {
      Supabase.instance.client.auth.onAuthStateChange.listen((e) {
        if (e.event == AuthChangeEvent.passwordRecovery) recovering = true;
        if (e.event == AuthChangeEvent.signedOut) recovering = false;
        notifyListeners();
      });
    }
  }

  /// Opened the "cambiar contraseña" link: ask for the new one before anything else.
  bool recovering = false;

  /// Without Supabase keys the app runs local-only, with no login.
  bool get signedIn =>
      !Env.hasSupabase || Supabase.instance.client.auth.currentSession != null;

  void doneRecovering() {
    recovering = false;
    notifyListeners();
  }
}

final _gate = _AuthGate();

final _router = GoRouter(
  initialLocation: '/',
  refreshListenable: _gate,
  redirect: (context, state) {
    final at = state.matchedLocation;
    if (!_gate.signedIn) return at == '/ingresar' ? null : '/ingresar';
    if (_gate.recovering) return at == '/nueva-clave' ? null : '/nueva-clave';
    if (at == '/ingresar' || at == '/nueva-clave') return '/';
    return null;
  },
  routes: [
    GoRoute(path: '/ingresar', builder: (_, _) => const AuthScreen()),
    GoRoute(
      path: '/nueva-clave',
      builder: (_, _) => NewPasswordScreen(onDone: _gate.doneRecovering),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => _Shell(shell: shell),
      branches: [
        StatefulShellBranch(
          routes: [GoRoute(path: '/', builder: (_, _) => const HomeScreen())],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/vender', builder: (_, _) => const SaleScreen()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/productos',
              builder: (_, _) => const ProductsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/fiados', builder: (_, _) => const CreditScreen()),
          ],
        ),
      ],
    ),
    GoRoute(path: '/cuenta', builder: (_, _) => const AccountScreen()),
    GoRoute(path: '/ia', builder: (_, _) => const AiScreen()),
    GoRoute(path: '/reportes', builder: (_, _) => const ReportsScreen()),
    GoRoute(path: '/pro', builder: (_, _) => const ProScreen()),
    GoRoute(path: '/cierre', builder: (_, _) => const DayCloseScreen()),
  ],
);

class LumoApp extends StatelessWidget {
  const LumoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Lumo',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      routerConfig: _router,
      locale: const Locale('es', 'PE'),
      supportedLocales: const [Locale('es', 'PE'), Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    );
  }
}

class _Shell extends ConsumerWidget {
  const _Shell({required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keeps background sync alive while the app is open, without rebuilding the shell.
    ref.listen(syncProvider, (_, _) {});
    final mq = MediaQuery.of(context);
    final keyboardOpen = mq.viewInsets.bottom > 0;
    final navPadding = keyboardOpen ? 0.0 : floatingNavSpace;

    return Scaffold(
      body: Stack(
        children: [
          // Screens see the bar as extra bottom padding: SafeArea, FABs and bottom
          // sheets of each tab land above it instead of under it.
          MediaQuery(
            data: mq.copyWith(
              padding: mq.padding.copyWith(
                bottom: mq.padding.bottom + navPadding,
              ),
              viewPadding: mq.viewPadding.copyWith(
                bottom: mq.viewPadding.bottom + navPadding,
              ),
            ),
            child: shell,
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AnimatedSlide(
              offset: keyboardOpen ? const Offset(0, 1.5) : Offset.zero,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: FloatingNav(
                index: shell.currentIndex,
                onSelect: (i) =>
                    shell.goBranch(i, initialLocation: i == shell.currentIndex),
                onAi: () => showLumoAiSheet(context),
                items: const [
                  (
                    icon: LucideIcons.house,
                    selectedIcon: LucideIcons600.house,
                    label: 'Inicio',
                  ),
                  (
                    icon: LucideIcons.shoppingCart,
                    selectedIcon: LucideIcons600.shoppingCart,
                    label: 'Vender',
                  ),
                  (
                    icon: LucideIcons.package,
                    selectedIcon: LucideIcons600.package,
                    label: 'Productos',
                  ),
                  (
                    icon: LucideIcons.usersRound,
                    selectedIcon: LucideIcons600.usersRound,
                    label: 'Fiados',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
