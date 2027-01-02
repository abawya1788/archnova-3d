import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/page_container.dart';
import '../../../../shared/widgets/responsive_grid.dart';
import '../../../../shared/widgets/section_header.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../shell/presentation/widgets/session_actions.dart';
import '../../../subscription/domain/entities/subscription_plan.dart';
import '../../../subscription/presentation/providers/subscription_providers.dart';
import '../../../subscription/presentation/widgets/subscription_banner.dart';
import '../../domain/entities/project.dart';
import '../../domain/failures/project_failure.dart';
import '../providers/project_providers.dart';
import '../widgets/dashboard_stat_card.dart';
import '../widgets/new_project_cta_card.dart';
import '../widgets/project_card.dart';
import '../../../../shared/widgets/app_text.dart';
import '../../../../core/localization/app_localizations.dart';

/// Main workspace: greeting, KPIs, creation entry point and the project list.
class ProjectsDashboardPage extends ConsumerWidget {
  const ProjectsDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Project>> projectsAsync = ref.watch(
      projectsControllerProvider,
    );
    final ProjectStats stats = ref.watch(projectStatsProvider);
    final AppUser? user = ref.watch(currentUserProvider);
    final bool isLoading = projectsAsync.isLoading;
    final List<Project> projects = projectsAsync.value ?? const <Project>[];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () =>
              ref.read(projectsControllerProvider.notifier).refresh(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: PageContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 24),
                  _DashboardHeader(user: user),
                  const SizedBox(height: 26),
                  _StatsSection(stats: stats, isLoading: isLoading),
                  const SizedBox(height: 20),
                  _CreationRow(isLoading: isLoading),
                  if (user?.isAdmin ?? false) ...<Widget>[
                    const SizedBox(height: 16),
                    const _AdminQuickCard(),
                  ],
                  const SizedBox(height: 34),
                  SectionHeader(
                    title: 'My Projects',
                    subtitle: isLoading
                        ? 'Loading your workspace…'
                        : '${projects.length} projects · '
                              '${Formatters.area(stats.totalAreaSquareMeters)} of land mapped',
                    trailing: IconButton(
                      tooltip: context.tr('Refresh'),
                      onPressed: () => ref
                          .read(projectsControllerProvider.notifier)
                          .refresh(),
                      icon: const Icon(Icons.refresh),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _ProjectList(
                    projectsAsync: projectsAsync,
                    projects: projects,
                    isLoading: isLoading,
                  ),
                  const SizedBox(height: 32),
                  const SubscriptionBanner(),
                  const SizedBox(height: 28),
                  Center(
                    child: AppText(
                      AppConfig.useMockData
                          ? 'Sprint 12 · mock workspace data'
                          : 'Sprint 12 · synced with Supabase',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface
                            .withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({this.user});

  final AppUser? user;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool isMobile = MediaQuery.sizeOf(context).width < 600;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                '${Formatters.greeting(DateTime.now())}, '
                '${user?.firstName ?? 'Architect'}',
                style: isMobile
                    ? theme.textTheme.headlineSmall
                    : theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: 6),
              AppText(
                'Here is where your land plans stand today.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        const SessionActions(),
      ],
    );
  }
}

class _StatsSection extends StatelessWidget {
  const _StatsSection({required this.stats, required this.isLoading});

  final ProjectStats stats;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    String value(int number) => isLoading ? '—' : '$number';

    return ResponsiveGrid(
      mobileColumns: 2,
      tabletColumns: 2,
      desktopColumns: 4,
      runSpacing: 12,
      spacing: 12,
      children: [
        DashboardStatCard(
          label: 'My Projects',
          value: value(stats.totalProjects),
          icon: Icons.folder_copy_outlined,
          color: AppColors.primary,
          caption: '${stats.activeProjects} in progress',
        ),
        DashboardStatCard(
          label: 'Land mapped',
          value: isLoading ? '—' : Formatters.area(stats.totalAreaSquareMeters),
          icon: Icons.landscape_outlined,
          color: AppColors.accent,
          caption: 'across all projects',
        ),
        DashboardStatCard(
          label: 'Rooms',
          value: value(stats.totalRooms),
          icon: Icons.meeting_room_outlined,
          color: AppColors.violet,
          caption: 'walls, doors & windows',
        ),
        DashboardStatCard(
          label: '3D previews',
          value: value(stats.projectsWithPlan),
          icon: Icons.view_in_ar_outlined,
          color: AppColors.amber,
          caption: 'open in the 3D view',
        ),
      ],
    );
  }
}

class _CreationRow extends StatelessWidget {
  const _CreationRow({required this.isLoading});

  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final Widget cta = NewProjectCtaCard(
      onStart: () => context.push(RoutePaths.newProject),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 900) {
          // IntrinsicHeight keeps both cards the same height without relying
          // on unbounded stretch constraints.
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: cta),
                const SizedBox(width: 16),
                Expanded(
                  flex: 2,
                  child: _SubscriptionQuickCard(isLoading: isLoading),
                ),
              ],
            ),
          );
        }
        return Column(
          children: [
            cta,
            const SizedBox(height: 16),
            _SubscriptionQuickCard(isLoading: isLoading),
          ],
        );
      },
    );
  }
}

class _SubscriptionQuickCard extends ConsumerWidget {
  const _SubscriptionQuickCard({required this.isLoading});

  final bool isLoading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final Color muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);
    final SubscriptionPlan plan = ref.watch(currentPlanProvider);

    return AppCard(
      onTap: () => context.go(RoutePaths.subscription),
      padding: const EdgeInsets.all(22),
      hasShadow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.amber.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.workspace_premium_outlined,
                  color: AppColors.amber,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppText(
                  'Subscription',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Icon(Icons.chevron_right, color: muted),
            ],
          ),
          const SizedBox(height: 14),
          AppText(
            isLoading
                ? 'Checking your plan…'
                : '${plan.name} plan · ${plan.maxProjects} project slots',
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
          const SizedBox(height: 14),
          AppText(
            'Unlock 3D walkthroughs, AI layout help and map drawing.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: muted,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProjectList extends ConsumerWidget {
  const _ProjectList({
    required this.projectsAsync,
    required this.projects,
    required this.isLoading,
  });

  final AsyncValue<List<Project>> projectsAsync;
  final List<Project> projects;
  final bool isLoading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (projectsAsync.hasError && !isLoading) {
      final Object error = projectsAsync.error!;
      return AppCard(
        child: EmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'Could not load your projects',
          message: error is ProjectFailure
              ? error.message
              : 'The backend did not respond. Check your connection and retry.',
          action: FilledButton.tonal(
            onPressed: () =>
                ref.read(projectsControllerProvider.notifier).refresh(),
            child: const AppText('Retry'),
          ),
        ),
      );
    }

    if (isLoading) {
      return const _ProjectSkeleton();
    }

    if (projects.isEmpty) {
      return AppCard(
        child: EmptyState(
          title: 'No projects yet',
          message:
              'Start by defining a plot of land — dimensions are enough '
              'to get going.',
          action: FilledButton.icon(
            onPressed: () => context.push(RoutePaths.newProject),
            icon: const Icon(Icons.add),
            label: const AppText('Create your first project'),
          ),
        ),
      );
    }

    return ResponsiveGrid(
      mobileColumns: 1,
      tabletColumns: 2,
      desktopColumns: 3,
      children: [
        for (final Project project in projects)
          ProjectCard(
            project: project,
            onTap: () => context.push(RoutePaths.projectDetail(project.id)),
          ),
      ],
    );
  }
}

class _ProjectSkeleton extends StatelessWidget {
  const _ProjectSkeleton();

  @override
  Widget build(BuildContext context) {
    final Color placeholder = Theme.of(context)
        .colorScheme
        .surfaceContainerHigh;

    Widget block() => AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Container(
            height: 104,
            decoration: BoxDecoration(
              color: placeholder,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(height: 14, width: 170, color: placeholder),
                const SizedBox(height: 10),
                Container(height: 10, width: 110, color: placeholder),
                const SizedBox(height: 18),
                Container(height: 10, width: 220, color: placeholder),
              ],
            ),
          ),
        ],
      ),
    );

    return ResponsiveGrid(
      mobileColumns: 1,
      tabletColumns: 2,
      desktopColumns: 3,
      children: [block(), block(), block()],
    );
  }
}

/// Entry point to the admin dashboard for accounts with the admin role.
///
/// The sidebar shows the same destination; this card makes it obvious on a
/// phone, where the bottom bar is the only navigation.
class _AdminQuickCard extends StatelessWidget {
  const _AdminQuickCard();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);

    return AppCard(
      onTap: () => context.go(RoutePaths.admin),
      padding: const EdgeInsets.all(20),
      hasShadow: true,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.violet.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.admin_panel_settings_outlined,
              color: AppColors.violet,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText('Admin dashboard', style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                AppText(
                  'Admins also see the platform dashboard in the sidebar.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: muted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: muted),
        ],
      ),
    );
  }
}
