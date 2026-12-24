import 'package:material_ui/material_ui.dart';

import '../../../../core/routing/route_paths.dart';

/// A single entry in the app navigation (sidebar or bottom bar).
class AppNavItem {
  const AppNavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.path,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String path;
}

/// Navigation entries, filtered by role.
///
/// The order must match the branch order in the router.
class AppNavDestinations {
  const AppNavDestinations._();

  static const AppNavItem projects = AppNavItem(
    label: 'My Projects',
    icon: Icons.dashboard_outlined,
    selectedIcon: Icons.dashboard,
    path: RoutePaths.projects,
  );

  static const AppNavItem subscription = AppNavItem(
    label: 'Subscription',
    icon: Icons.workspace_premium_outlined,
    selectedIcon: Icons.workspace_premium,
    path: RoutePaths.subscription,
  );

  static const AppNavItem admin = AppNavItem(
    label: 'Admin',
    icon: Icons.admin_panel_settings_outlined,
    selectedIcon: Icons.admin_panel_settings,
    path: RoutePaths.admin,
  );

  static List<AppNavItem> forRole({required bool isAdmin}) {
    return <AppNavItem>[
      projects,
      subscription,
      if (isAdmin) admin,
    ];
  }
}
