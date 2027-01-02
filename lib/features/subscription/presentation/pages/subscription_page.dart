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
import '../../domain/entities/user_subscription.dart';
import '../providers/billing_controller.dart';
import '../providers/subscription_providers.dart';
import '../widgets/plan_card.dart';
import '../../../../shared/widgets/app_text.dart';

/// Pricing screen backed by Stripe Checkout.
///
/// Prices still come from [subscriptionPlansProvider]; the *current* plan and
/// every payment action come from [billingControllerProvider]. The page re-reads
/// the subscription when the app comes back from the Stripe tab.
class SubscriptionPage extends ConsumerStatefulWidget {
  const SubscriptionPage({super.key});

  @override
  ConsumerState<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends ConsumerState<SubscriptionPage>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Checkout and the portal run in another tab/browser: whatever Stripe
      // wrote is only visible after a refetch.
      ref.read(billingControllerProvider.notifier).refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<SubscriptionPlan> plans = ref.watch(subscriptionPlansProvider);
    final BillingCycle cycle = ref.watch(billingCycleProvider);
    final BillingState billing = ref.watch(billingControllerProvider);
    final AsyncValue<UserSubscription> subscriptionAsync = ref.watch(
      currentSubscriptionProvider,
    );
    final UserSubscription subscription =
        subscriptionAsync.value ?? const UserSubscription.free();
    final SubscriptionPlan current = ref.watch(currentPlanProvider);
    final ThemeData theme = Theme.of(context);

    // Surface every billing outcome once, then clear it so it does not repeat
    // on the next rebuild.
    ref.listen<BillingState>(billingControllerProvider, (_, BillingState next) {
      final String? message = next.message;
      if (message == null) return;
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: AppText(message)));
      ref.read(billingControllerProvider.notifier).acknowledge();
    });

    Future<void> onSelect(SubscriptionPlan plan) =>
        ref.read(billingControllerProvider.notifier).choose(plan, cycle);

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
                          AppText(
                            'Subscription',
                            style: MediaQuery.sizeOf(context).width < 600
                                ? theme.textTheme.headlineSmall
                                : theme.textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 6),
                          AppText(
                            'You are on ${current.name}. Upgrade for 3D '
                            'walkthroughs, map drawing and AI layout help.',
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
                    const SessionActions(),
                  ],
                ),
                const SizedBox(height: 18),
                _CurrentPlanBanner(
                  subscription: subscription,
                  planName: current.name,
                  isBusy: billing.isBusy,
                  onManage: () =>
                      ref.read(billingControllerProvider.notifier).manage(),
                ),
                const SizedBox(height: 24),
                Center(child: _BillingToggle(cycle: cycle)),
                const SizedBox(height: 8),
                Center(
                  child: AppText(
                    cycle == BillingCycle.yearly
                        ? 'Two months free when billed yearly'
                        : 'Switch to yearly and save up to 21%',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: 0.55,
                      ),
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
                      PlanCard(
                        plan: plan,
                        cycle: cycle,
                        onSelect: onSelect,
                        isCurrent: plan.id == current.id,
                        isBusy:
                            billing.isBusy &&
                            billing.pendingPlan?.id == plan.id,
                      ),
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
                      const Icon(
                        Icons.info_outline,
                        color: AppColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AppText(
                          'Payments are handled by Stripe Checkout. ArchNova '
                          'never sees your card; you can cancel or change the '
                          'card from the customer portal at any time.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.7,
                            ),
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
        child: AppText(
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
          AppText(title, style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          AppText(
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

/// Shows the plan Stripe has on file and the button that opens the portal.
///
/// Free users get an invitation to upgrade instead, because there is no Stripe
/// subscription to manage yet.
class _CurrentPlanBanner extends StatelessWidget {
  const _CurrentPlanBanner({
    required this.subscription,
    required this.planName,
    required this.isBusy,
    required this.onManage,
  });

  final UserSubscription subscription;
  final String planName;
  final bool isBusy;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool paid = subscription.isPaid;

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      borderColor: (paid ? AppColors.accent : AppColors.primary).withValues(
        alpha: 0.28,
      ),
      child: Row(
        children: [
          Icon(
            paid ? Icons.verified_outlined : Icons.explore_outlined,
            color: paid ? AppColors.accent : AppColors.primary,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                AppText(
                  paid
                      ? '$planName · ${subscription.status.label}'
                      : 'Free plan',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                AppText(
                  _caption(),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
                  ),
                ),
              ],
            ),
          ),
          if (paid && subscription.managesInStripe) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: isBusy ? null : onManage,
              child: const AppText('Manage billing'),
            ),
          ],
        ],
      ),
    );
  }

  String _caption() {
    if (!subscription.isPaid) {
      return '2 projects, 2D plans and 3D previews. Upgrade when you need more.';
    }
    final DateTime? end = subscription.currentPeriodEnd;
    final String renewal = end == null
        ? 'Renews automatically.'
        : '${subscription.cancelAtPeriodEnd ? 'Ends' : 'Renews'} on '
              '${end.day.toString().padLeft(2, '0')}/'
              '${end.month.toString().padLeft(2, '0')}/${end.year}.';
    return 'Billed ${subscription.cycle.label.toLowerCase()} · $renewal';
  }
}
