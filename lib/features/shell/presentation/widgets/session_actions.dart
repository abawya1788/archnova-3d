import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/theme_mode_provider.dart';
import '../../../../shared/widgets/theme_mode_button.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/presentation/providers/auth_providers.dart';

/// Theme toggle + account menu, reused by every page header.
class SessionActions extends ConsumerWidget {
  const SessionActions({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppUser? user = ref.watch(currentUserProvider);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ThemeModeButton(),
        const SizedBox(width: 10),
        _AccountMenu(user: user),
      ],
    );
  }
}

class _AccountMenu extends ConsumerWidget {
  const _AccountMenu({this.user});

  final AppUser? user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return PopupMenuButton<String>(
      tooltip: 'Account',
      offset: const Offset(0, 52),
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outline),
      ),
      onSelected: (value) {
        if (value == 'signout') {
          ref.read(authControllerProvider.notifier).signOut();
        }
        if (value == 'admin') context.go(RoutePaths.admin);
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user?.fullName ?? 'Guest architect',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 2),
              Text(
                user?.email ?? 'not signed in',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurface.withValues(alpha: 0.6),
                    ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        if (user?.isAdmin ?? false)
          const PopupMenuItem<String>(
            value: 'admin',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.admin_panel_settings_outlined),
              title: Text('Admin dashboard'),
            ),
          ),
        PopupMenuItem<String>(
          value: 'theme',
          onTap: () => ref.read(themeModeProvider.notifier).cycle(),
          child: const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.brightness_6_outlined),
            title: Text('Switch theme'),
          ),
        ),
        const PopupMenuItem<String>(
          value: 'signout',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.logout, color: Colors.redAccent),
            title: Text('Sign out'),
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
        ),
        child: CircleAvatar(
          radius: 17,
          backgroundColor: scheme.primary.withValues(alpha: 0.14),
          child: Text(
            user?.initials ?? 'A',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
      ),
    );
  }
}
