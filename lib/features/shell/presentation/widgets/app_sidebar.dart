import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import 'app_nav_destinations.dart';
import '../../../../shared/widgets/app_text.dart';

/// Desktop / tablet navigation rail with the brand at the top and the account
/// block pinned to the bottom.
class AppSidebar extends ConsumerWidget {
  const AppSidebar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onSelect,
    this.extended = true,
  });

  final List<AppNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelect;

  /// Compact icon-only rail when the window is narrow.
  final bool extended;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final double width = extended ? 260 : 86;

    return Container(
      width: width,
      color: scheme.surface,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: extended ? 6 : 0),
                child: Align(
                  alignment: extended ? Alignment.centerLeft : Alignment.center,
                  child: extended
                      ? const AppLogo(markSize: 38)
                      : const AppLogo(markSize: 36, showWordmark: false),
                ),
              ),
              const SizedBox(height: 34),
              for (int i = 0; i < items.length; i++) ...[
                _SidebarTile(
                  item: items[i],
                  selected: i == currentIndex,
                  extended: extended,
                  onTap: () => onSelect(i),
                ),
                const SizedBox(height: 8),
              ],
              const Spacer(),
              if (extended) ...[
                const _SignOutTile(),
                const SizedBox(height: 16),
              ],
              Padding(
                padding: EdgeInsets.only(top: extended ? 0 : 8),
                child: extended
                    ? AppText(
                        'v${AppConfig.appVersion} · Sprint 11',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurface.withValues(alpha: 0.4),
                        ),
                      )
                    : Icon(
                        Icons.info_outline,
                        size: 16,
                        color: scheme.onSurface.withValues(alpha: 0.35),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({
    required this.item,
    required this.selected,
    required this.onTap,
    required this.extended,
  });

  final AppNavItem item;
  final bool selected;
  final VoidCallback onTap;
  final bool extended;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Color contentColor = selected
        ? scheme.primary
        : scheme.onSurface.withValues(alpha: 0.68);

    final Widget tile = Container(
      padding: EdgeInsets.symmetric(
        horizontal: extended ? 14 : 0,
        vertical: 13,
      ),
      decoration: BoxDecoration(
        color: selected
            ? scheme.primary.withValues(alpha: 0.12)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: selected
              ? scheme.primary.withValues(alpha: 0.24)
              : Colors.transparent,
        ),
      ),
      child: extended
          ? Row(
              children: [
                Icon(
                  selected ? item.selectedIcon : item.icon,
                  size: 20,
                  color: contentColor,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppText(
                    item.label,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: contentColor,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
                if (selected)
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: AppColors.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            )
          : Center(
              child: Icon(
                selected ? item.selectedIcon : item.icon,
                size: 22,
                color: contentColor,
              ),
            ),
    );

    return Tooltip(
      message: extended ? '' : context.tr(item.label),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: tile,
        ),
      ),
    );
  }
}

class _SignOutTile extends ConsumerWidget {
  const _SignOutTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => ref.read(authControllerProvider.notifier).signOut(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(
              Icons.logout,
              size: 18,
              color: scheme.onSurface.withValues(alpha: 0.6),
            ),
            const SizedBox(width: 12),
            AppText(
              'Sign out',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
