import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/gradient_button.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../domain/entities/subscription_plan.dart';
import '../../../../shared/widgets/app_text.dart';

/// One pricing tier.
class PlanCard extends StatelessWidget {
  const PlanCard({
    super.key,
    required this.plan,
    required this.cycle,
    required this.onSelect,
    this.isCurrent = false,
    this.isBusy = false,
  });

  final SubscriptionPlan plan;
  final BillingCycle cycle;
  final ValueChanged<SubscriptionPlan> onSelect;

  /// True for the plan the user is actually subscribed to (from Stripe), not
  /// from the static demo data.
  final bool isCurrent;

  /// True while a checkout for this plan is being prepared.
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final double price = plan.priceFor(cycle);

    return AppCard(
      hasShadow: true,
      padding: const EdgeInsets.all(22),
      borderColor: plan.isPopular
          ? AppColors.primary.withValues(alpha: 0.55)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: AppText(plan.name, style: theme.textTheme.titleLarge),
              ),
              if (isCurrent)
                const StatusPill(
                  label: 'Current',
                  color: AppColors.accent,
                  icon: Icons.check_circle,
                )
              else if (plan.isPopular)
                const StatusPill(
                  label: 'Most popular',
                  color: AppColors.primary,
                  icon: Icons.star_outline,
                ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 42,
            child: AppText(
              plan.tagline,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: muted,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              AppText(
                plan.isFree ? 'Free' : Currency.format(price),
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 38,
                ),
              ),
              if (!plan.isFree) ...[
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppText(
                    cycle == BillingCycle.monthly ? '/ month' : '/ year',
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          AppText(
            plan.isFree
                ? 'No card required'
                : cycle == BillingCycle.monthly
                ? 'Billed monthly, cancel anytime'
                : '≈ ${Currency.format(plan.effectiveMonthlyPriceFor(cycle))} / month · '
                      'save ${plan.yearlySavingPercent}%',
            style: theme.textTheme.labelSmall?.copyWith(
              color: plan.isPopular ? AppColors.primary : muted,
            ),
          ),
          const SizedBox(height: 20),
          const Divider(),
          const SizedBox(height: 16),
          for (final String feature in plan.features) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.check_circle_outline,
                    size: 17,
                    color: AppColors.accent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppText(
                    feature,
                    style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          const Spacer(),
          if (isCurrent)
            SizedBox(
              height: 48,
              width: double.infinity,
              child: OutlinedButton(
                onPressed: null,
                child: const AppText('Current plan'),
              ),
            )
          else
            GradientButton(
              label: isBusy
                  ? 'Opening Stripe…'
                  : plan.isPopular
                  ? 'Upgrade to ${plan.name}'
                  : 'Choose ${plan.name}',
              height: 48,
              onPressed: isBusy ? null : () => onSelect(plan),
            ),
        ],
      ),
    );
  }
}
