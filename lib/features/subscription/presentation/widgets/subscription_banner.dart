import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../domain/entities/subscription_plan.dart';
import '../providers/subscription_providers.dart';
import '../../../../shared/widgets/app_text.dart';

/// Dashboard strip that advertises the next plan tier.
class SubscriptionBanner extends ConsumerWidget {
  const SubscriptionBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SubscriptionPlan plan = ref.watch(currentPlanProvider);
    final ThemeData theme = Theme.of(context);
    final bool isNarrow = MediaQuery.sizeOf(context).width < 520;

    final Widget details = Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: AppColors.amber.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.workspace_premium,
            color: AppColors.amber,
            size: 24,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                'You are on the ${plan.name} plan',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 3),
              AppText(
                plan.isFree
                    ? 'Upgrade for 3D walkthroughs, map drawing and structural rules.'
                    : 'Thanks for supporting ArchNova 3D. Manage your billing anytime.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final Widget action = FilledButton.tonalIcon(
      onPressed: () => context.go(RoutePaths.subscription),
      icon: const Icon(Icons.arrow_outward, size: 18),
      label: AppText(plan.isFree ? 'View plans' : 'Manage plan'),
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 46),
        backgroundColor: AppColors.amber.withValues(alpha: 0.16),
        foregroundColor: AppColors.amber,
      ),
    );

    return AppCard(
      backgroundColor: AppColors.amber.withValues(alpha: 0.06),
      borderColor: AppColors.amber.withValues(alpha: 0.25),
      padding: const EdgeInsets.all(18),
      child: isNarrow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [details, const SizedBox(height: 14), action],
            )
          : Row(
              children: [
                Expanded(child: details),
                const SizedBox(width: 16),
                action,
              ],
            ),
    );
  }
}
