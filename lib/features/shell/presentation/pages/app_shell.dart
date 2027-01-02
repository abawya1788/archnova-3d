import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../widgets/app_nav_destinations.dart';
import '../widgets/app_sidebar.dart';

/// Adaptive app shell: sidebar on desktop/tablet, bottom bar on phones.
///
/// The branch index is owned by [StatefulNavigationShell], which keeps each
/// tab's navigation stack alive when switching.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool isAdmin = ref.watch(
      authControllerProvider.select((session) => session.isAdmin),
    );
    final List<AppNavItem> items = AppNavDestinations.forRole(isAdmin: isAdmin);
    final ThemeData theme = Theme.of(context);

    void onSelect(int index) {
      navigationShell.goBranch(
        index,
        initialLocation: index == navigationShell.currentIndex,
      );
    }

    final bool useSidebar = MediaQuery.sizeOf(context).width >= 900;

    if (useSidebar) {
      final bool extended = MediaQuery.sizeOf(context).width >= 1180;

      return Scaffold(
        body: Row(
          children: [
            AppSidebar(
              items: items,
              currentIndex: navigationShell.currentIndex,
              onSelect: onSelect,
              extended: extended,
            ),
            VerticalDivider(width: 1, color: theme.colorScheme.outline),
            Expanded(child: navigationShell),
          ],
        ),
      );
    }

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: theme.colorScheme.outline)),
        ),
        child: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: onSelect,
          height: 68,
          destinations: [
            for (final AppNavItem item in items)
              NavigationDestination(
                icon: Icon(item.icon),
                selectedIcon: Icon(item.selectedIcon),
                label: context.tr(item.label),
              ),
          ],
        ),
      ),
    );
  }
}
