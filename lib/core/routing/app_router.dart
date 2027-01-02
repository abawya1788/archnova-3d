import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/admin/presentation/pages/admin_dashboard_page.dart';
import '../../features/auth/domain/entities/auth_session.dart';
import '../../features/auth/presentation/pages/auth_page.dart';
import '../../features/auth/presentation/providers/auth_providers.dart';
import '../../features/assistant/presentation/pages/ai_assistant_page.dart';
import '../../features/design/presentation/pages/floor_plan_page.dart';
import '../../features/projects/presentation/pages/new_project_page.dart';
import '../../features/projects/presentation/pages/project_detail_page.dart';
import '../../features/projects/presentation/pages/projects_dashboard_page.dart';
import '../../features/shell/presentation/pages/app_shell.dart';
import '../../features/splash/presentation/pages/splash_page.dart';
import '../../features/subscription/presentation/pages/subscription_page.dart';
import '../constants/app_constants.dart';
import '../theme/app_colors.dart';
import 'route_paths.dart';
import '../../shared/widgets/app_text.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'root',
);

/// Bridges Riverpod auth state to go_router's [refreshListenable] without
/// rebuilding the router (and losing navigation state) on every change.
class _AuthRefreshListenable extends ChangeNotifier {
  AuthSession _session = const AuthSession.unknown();

  AuthSession get session => _session;

  void update(AuthSession next) {
    if (next.status == _session.status && next.isAdmin == _session.isAdmin) {
      return;
    }
    _session = next;
    notifyListeners();
  }
}

/// Application router with role-aware guards.
///
/// * [AuthStatus.unknown] keeps the splash screen visible.
/// * Signed-out users are sent to `/login`.
/// * The admin branch requires an admin role.
final routerProvider = Provider<GoRouter>((ref) {
  final _AuthRefreshListenable refresh = _AuthRefreshListenable();

  ref.listen<AuthSession>(
    authControllerProvider,
    (_, AuthSession next) => refresh.update(next),
    fireImmediately: true,
  );
  ref.onDispose(refresh.dispose);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: RoutePaths.splash,
    refreshListenable: refresh,
    debugLogDiagnostics: false,
    redirect: (BuildContext context, GoRouterState state) {
      final AuthSession session = refresh.session;
      final String location = state.matchedLocation;
      final bool atSplash = location == RoutePaths.splash;
      final bool atLogin = location == RoutePaths.login;

      switch (session.status) {
        case AuthStatus.unknown:
          return atSplash ? null : RoutePaths.splash;
        case AuthStatus.unauthenticated:
          return atLogin ? null : RoutePaths.login;
        case AuthStatus.authenticated:
          if (atSplash || atLogin) return RoutePaths.projects;
          if (location.startsWith(RoutePaths.admin) && !session.isAdmin) {
            return RoutePaths.projects;
          }
          return null;
      }
    },
    routes: [
      GoRoute(
        path: RoutePaths.splash,
        builder: (context, state) => const SplashPage(),
      ),
      GoRoute(
        path: RoutePaths.login,
        pageBuilder: (context, state) => _fadePage(state, const AuthPage()),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.projects,
                builder: (context, state) => const ProjectsDashboardPage(),
                routes: [
                  GoRoute(
                    path: 'new',
                    parentNavigatorKey: _rootNavigatorKey,
                    pageBuilder: (context, state) =>
                        _slidePage(state, const NewProjectPage()),
                  ),
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: _rootNavigatorKey,
                    pageBuilder: (context, state) => _slidePage(
                      state,
                      ProjectDetailPage(
                        projectId: state.pathParameters['id'] ?? '',
                      ),
                    ),
                    routes: <RouteBase>[
                      GoRoute(
                        path: RoutePaths.projectAssistantSegment,
                        parentNavigatorKey: _rootNavigatorKey,
                        pageBuilder: (context, state) => _slidePage(
                          state,
                          AiAssistantPage(
                            projectId: state.pathParameters['id'] ?? '',
                          ),
                        ),
                      ),
                      GoRoute(
                        path: RoutePaths.projectDesignSegment,
                        parentNavigatorKey: _rootNavigatorKey,
                        pageBuilder: (context, state) => _slidePage(
                          state,
                          FloorPlanPage(
                            projectId: state.pathParameters['id'] ?? '',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.subscription,
                builder: (context, state) => const SubscriptionPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.admin,
                builder: (context, state) => const AdminDashboardPage(),
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) =>
        _RouteNotFoundPage(location: state.uri.toString()),
  );
});

Page<void> _fadePage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: AppConstants.routeTransitionDuration,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      );
    },
  );
}

Page<void> _slidePage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: AppConstants.routeTransitionDuration,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final Animation<Offset> offset = Tween<Offset>(
        begin: const Offset(0, 0.03),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic));

      return SlideTransition(
        position: offset,
        child: FadeTransition(opacity: animation, child: child),
      );
    },
  );
}

class _RouteNotFoundPage extends StatelessWidget {
  const _RouteNotFoundPage({required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.explore_off_outlined,
                size: 56,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 16),
              AppText('Page not found', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 8),
              AppText(
                location,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => context.go(RoutePaths.projects),
                icon: const Icon(Icons.dashboard_outlined),
                label: const AppText('Back to dashboard'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
