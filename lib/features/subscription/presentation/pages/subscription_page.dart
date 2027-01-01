import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/equal_height_grid.dart';
import '../../../../shared/widgets/page_container.dart';
import '../../../../shared/widgets/responsive_grid.dart';
import '../../../../shared/widgets/section_header.dart';
import '../../../shell/presentation/widgets/session_actions.dart';
import '../../domain/entities/subscription_plan.dart';
import '../providers/subscription_providers.dart';
import '../widgets/plan_card.dart';

/// Pricing screen. Checkout is intentionally disabled in Sprint 1.
class SubscriptionPage extends ConsumerWidget {
  const SubscriptionPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<SubscriptionPlan> plans = ref.watch(subscriptionPlansProvider);
    final SubscriptionPlan current = ref.watch(currentPlanProvider);
    final BillingCycle cycle = ref.watch(billingCycleProvider);
    final ThemeData theme = Theme.of(context);

    void onSelect(SubscriptionPlan plan) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${plan.name} selected · secure checkout arrives with Stripe in a '
            'later sprint. No charge was made.',
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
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
                          Text(
                            'Subscription',
                            style:
                                MediaQuery.sizeOf(context).width < 600
                                    ? theme.textTheme.headlineSmall
                                    : theme.textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'You are on ${current.name}. Upgrade for 3D '
                            'walkthroughs, map drawing and AI layout help.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.62),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    const SessionActions(),
                  ],
                ),
                const SizedBox(height: 24),
                Center(child: _BillingToggle(cycle: cycle)),
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    cycle == BillingCycle.yearly
                        ? 'Two months free when billed yearly'
                        : 'Switch to yearly and save up to 21%',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                EqualHeightGrid(
                  mobileColumns: 1,
                  tabletColumns: 2,
                  desktopColumns: 3,
                  children: [
                    for (final SubscriptionPlan plan in plans)
                      PlanCard(plan: plan, cycle: cycle, onSelect: onSelect),
                  ],
                ),
                const SizedBox(height: 34),
                SectionHeader(
                  title: 'Included in every plan',
                  subtitle: 'The core planner is always free to explore.',
                ),
                const SizedBox(height: 16),
                ResponsiveGrid(
                  mobileColumns: 1,
                  tabletColumns: 3,
                  desktopColumns: 3,
                  children: const [
                    _PerkCard(
                      icon: Icons.shield_outlined,
                      title: 'Your data, your land',
                      message:
                          'Projects stay private to your account and can be '
                          'exported at any time.',
                    ),
                    _PerkCard(
                      icon: Icons.devices,
                      title: 'Everywhere you work',
                      message:
                          'Web, Android, iOS and desktop share the same '
                          'workspace.',
                    ),
                    _PerkCard(
                      icon: Icons.auto_awesome,
                      title: 'AI planning (soon)',
                      message:
                          'Layout suggestions that respect your boundary and '
                          'structural rules.',
                      accent: AppColors.amber,
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                AppCard(
                  padding: const EdgeInsets.all(18),
                  backgroundColor: AppColors.primary.withValues(alpha: 0.05),
                  borderColor: AppColors.primary.withValues(alpha: 0.18),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline,
                          color: AppColors.primary, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Sprint 2 preview: plans and prices are mock data and '
                          'no payment provider is connected yet.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.7),
                            height: 1.45,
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
    );
  }
}

class _BillingToggle extends ConsumerWidget {
  const _BillingToggle({required this.cycle});

  final BillingCycle cycle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final BillingCycle option in BillingCycle.values)
            _ToggleOption(
              label: option.label,
              selected: cycle == option,
              onTap: () =>
                  ref.read(billingCycleProvider.notifier).setCycle(option),
            ),
        ],
      ),
    );
  }
}

class _ToggleOption extends StatelessWidget {
  const _ToggleOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? theme.colorScheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: theme.textTheme.labelLarge?.copyWith(
            color: selected
                ? theme.colorScheme.onPrimary
                : theme.colorScheme.onSurface.withValues(alpha: 0.7),
          ),
        ),
      ),
    );
  }
}

class _PerkCard extends StatelessWidget {
  const _PerkCard({
    required this.icon,
    required this.title,
    required this.message,
    this.accent = AppColors.primary,
  });

  final IconData icon;
  final String title;
  final String message;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: accent, size: 20),
          ),
          const SizedBox(height: 14),
          Text(title, style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          Text(
            message,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}
