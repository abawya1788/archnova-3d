import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/page_container.dart';
import '../../../../shared/widgets/responsive_grid.dart';
import '../../../../shared/widgets/section_header.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../../shell/presentation/widgets/session_actions.dart';
import '../../domain/entities/admin_overview.dart';
import '../../domain/failures/admin_failure.dart';
import '../providers/admin_providers.dart';
import '../widgets/admin_stat_tile.dart';
import '../widgets/projects_activity_chart.dart';
import '../../../../shared/widgets/app_text.dart';
import '../../../../core/localization/app_localizations.dart';

/// Read-only platform dashboard for accounts with the admin role.
class AdminDashboardPage extends ConsumerWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<AdminOverview> overviewAsync = ref.watch(
      adminOverviewProvider,
    );
    final bool usesMockData = ref.watch(adminUsesMockDataProvider);
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async => ref.invalidate(adminOverviewProvider),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: PageContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 24),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.admin_panel_settings,
                                    color: AppColors.primary,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: AppText(
                                    'Admin dashboard',
                                    style:
                                        MediaQuery.sizeOf(context).width < 600
                                        ? theme.textTheme.headlineSmall
                                        : theme.textTheme.headlineMedium,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            AppText(
                              usesMockData
                                  ? 'Platform health across every workspace · sample data'
                                  : 'Platform health across every workspace · live',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: 0.62,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      IconButton(
                        tooltip: context.tr('Refresh metrics'),
                        onPressed: () => ref.invalidate(adminOverviewProvider),
                        icon: const Icon(Icons.refresh),
                      ),
                      const SizedBox(width: 4),
                      const SessionActions(),
                    ],
                  ),
                  const SizedBox(height: 26),
                  overviewAsync.when(
                    loading: () => const _AdminSkeleton(),
                    error: (error, _) => AppCard(
                      child: EmptyState(
                        icon: Icons.cloud_off_outlined,
                        title: 'Metrics unavailable',
                        message: error is AdminFailure
                            ? error.message
                            : 'The admin source returned an error.',
                        action: FilledButton.tonal(
                          onPressed: () =>
                              ref.invalidate(adminOverviewProvider),
                          child: const AppText('Retry'),
                        ),
                      ),
                    ),
                    data: (overview) => _AdminContent(overview: overview),
                  ),
                  const SizedBox(height: 26),
                  AppCard(
                    padding: const EdgeInsets.all(18),
                    backgroundColor: AppColors.primary.withValues(alpha: 0.05),
                    borderColor: AppColors.primary.withValues(alpha: 0.18),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.lock_outline,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: AppText(
                            'This route is restricted to accounts with the '
                            'admin role. On mock data, sign in with an email '
                            'starting with "admin" (for example '
                            'admin@archnova.dev) to preview it. With Supabase, '
                            'the role comes from public.users.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.7,
                              ),
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminContent extends StatelessWidget {
  const _AdminContent({required this.overview});

  final AdminOverview overview;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ResponsiveGrid(
          mobileColumns: 2,
          tabletColumns: 2,
          desktopColumns: 4,
          spacing: 12,
          runSpacing: 12,
          children: [
            AdminStatTile(
              label: 'Total users',
              value: Formatters.grouped(overview.totalUsers),
              icon: Icons.group_outlined,
              color: AppColors.primary,
              deltaLabel: '+${overview.usersLast7Days} this week',
            ),
            AdminStatTile(
              label: 'Total projects',
              value: Formatters.grouped(overview.totalProjects),
              icon: Icons.folder_copy_outlined,
              color: AppColors.accent,
              deltaLabel: '+${overview.projectsLast7Days} this week',
            ),
            AdminStatTile(
              label: 'Paid subscribers',
              value: Formatters.grouped(overview.paidSubscribers),
              icon: Icons.workspace_premium_outlined,
              color: AppColors.violet,
              deltaLabel:
                  '${overview.conversionRate.toStringAsFixed(1)}% conversion',
            ),
            AdminStatTile(
              label: 'Monthly revenue',
              value: Currency.format(overview.monthlyRevenue),
              icon: Icons.payments_outlined,
              color: AppColors.amber,
              deltaLabel: 'MRR · excludes taxes',
            ),
          ],
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final Widget chart = AppCard(
              hasShadow: true,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    'New projects & sign-ups',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  AppText(
                    'Daily volume for the current week',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface
                          .withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 18),
                  ProjectsActivityChart(data: overview.weeklyActivity),
                ],
              ),
            );

            final Widget breakdown = _PlanBreakdown(overview: overview);

            if (constraints.maxWidth >= 900) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: chart),
                  const SizedBox(width: 16),
                  Expanded(flex: 2, child: breakdown),
                ],
              );
            }
            return Column(
              children: [chart, const SizedBox(height: 16), breakdown],
            );
          },
        ),
        const SizedBox(height: 20),
        _RecentUsers(users: overview.recentUsers),
      ],
    );
  }
}

class _PlanBreakdown extends StatelessWidget {
  const _PlanBreakdown({required this.overview});

  final AdminOverview overview;

  static const Map<String, Color> _colors = {
    'Explorer': AppColors.primary,
    'Architect': AppColors.accent,
    'Studio': AppColors.amber,
  };

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final int total = overview.planBreakdown.values.fold(0, (a, b) => a + b);

    return AppCard(
      hasShadow: true,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText('Plan mix', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          AppText(
            'Distribution of active accounts',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 20),
          for (final MapEntry<String, int> entry
              in overview.planBreakdown.entries) ...[
            Row(
              children: [
                Expanded(
                  child: AppText(entry.key, style: theme.textTheme.bodyMedium),
                ),
                AppText(
                  '${Formatters.grouped(entry.value)} · '
                  '${total == 0 ? 0 : ((entry.value / total) * 100).round()}%',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : entry.value / total,
                minHeight: 9,
                backgroundColor: theme.colorScheme.surfaceContainerHigh,
                valueColor: AlwaysStoppedAnimation<Color>(
                  _colors[entry.key] ?? AppColors.primary,
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          AppText(
            'Paid conversion ${overview.conversionRate.toStringAsFixed(1)}%',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentUsers extends StatelessWidget {
  const _RecentUsers({required this.users});

  final List<AdminUserSummary> users;

  Color _planColor(String plan) => switch (plan) {
    'Studio' => AppColors.amber,
    'Architect' => AppColors.accent,
    _ => AppColors.primary,
  };

  String _initials(String name) {
    final List<String> parts = name
        .split(' ')
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return AppCard(
      hasShadow: true,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: 'Newest accounts',
            subtitle: 'Latest sign-ups across all plans',
            trailing: StatusPill(
              label: '${users.length} new',
              color: AppColors.accent,
              icon: Icons.fiber_new_outlined,
            ),
          ),
          const SizedBox(height: 14),
          for (final AdminUserSummary user in users) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                    child: AppText(
                      _initials(user.name),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText(
                          user.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        AppText(
                          user.email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.58,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  StatusPill(label: user.plan, color: _planColor(user.plan)),
                  const SizedBox(width: 12),
                  AppText(
                    Formatters.relativeTime(user.joinedAt),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
                ],
              ),
            ),
            if (user != users.last) const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}

class _AdminSkeleton extends StatelessWidget {
  const _AdminSkeleton();

  @override
  Widget build(BuildContext context) {
    final Color placeholder = Theme.of(context)
        .colorScheme
        .surfaceContainerHigh;

    Widget block({double height = 120}) => AppCard(
      padding: EdgeInsets.zero,
      child: Container(height: height, color: placeholder),
    );

    return Column(
      children: [
        ResponsiveGrid(
          mobileColumns: 2,
          desktopColumns: 4,
          spacing: 12,
          runSpacing: 12,
          children: [block(), block(), block(), block()],
        ),
        const SizedBox(height: 16),
        block(height: 220),
      ],
    );
  }
}
