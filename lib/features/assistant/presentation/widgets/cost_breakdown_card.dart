import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/currency.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../domain/cost_estimator.dart';
import '../../../../shared/widgets/app_text.dart';

/// Indicative budget for a proposal: material tier, line items and total band.
class CostBreakdownCard extends StatelessWidget {
  const CostBreakdownCard({
    super.key,
    required this.estimate,
    required this.onTierChanged,
    this.busy = false,
  });

  final CostEstimate estimate;
  final ValueChanged<MaterialTier> onTierChanged;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.calculate_outlined, size: 18, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: AppText(
                  'Estimated cost',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              AppText(
                '${Currency.format(estimate.costPerSqm)}/m²',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          AppText(
            'Indicative only — real prices come from your contractor and local '
            'rates.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<MaterialTier>(
              showSelectedIcon: false,
              segments: <ButtonSegment<MaterialTier>>[
                for (final MaterialTier tier in MaterialTier.values)
                  ButtonSegment<MaterialTier>(
                    value: tier,
                    label: AppText(tier.label),
                  ),
              ],
              selected: <MaterialTier>{estimate.tier},
              onSelectionChanged: busy
                  ? null
                  : (Set<MaterialTier> selection) =>
                        onTierChanged(selection.first),
            ),
          ),
          const SizedBox(height: 12),
          AppText(
            estimate.tier.description,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurface.withValues(alpha: 0.66),
            ),
          ),
          const SizedBox(height: 14),
          for (final CostLine line in estimate.lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: AppText(
                      line.label,
                      style: theme.textTheme.bodyMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 10),
                  AppText(
                    '${_quantity(line.quantity)} ${line.unit}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 92,
                    child: AppText(
                      Currency.format(line.total),
                      textAlign: TextAlign.right,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const Divider(height: 26),
          _TotalRow(
            label: 'Subtotal',
            value: Currency.format(estimate.subtotal),
          ),
          _TotalRow(
            label: 'Contingency ${(estimate.contingencyRate * 100).round()}%',
            value: Currency.format(estimate.contingency),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      AppText(
                        'Total for ${Formatters.area(estimate.builtAreaSqm)}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.onSurface.withValues(alpha: 0.7),
                        ),
                      ),
                      const SizedBox(height: 2),
                      AppText(
                        '${Currency.format(estimate.low)} – '
                        '${Currency.format(estimate.high)}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                AppText(
                  '${estimate.doors} doors · ${estimate.windows} windows',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _quantity(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);
}

class _TotalRow extends StatelessWidget {
  const _TotalRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: <Widget>[
          Expanded(
            child: AppText(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
          ),
          AppText(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
