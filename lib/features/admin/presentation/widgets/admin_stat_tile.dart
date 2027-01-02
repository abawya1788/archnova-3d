import 'package:material_ui/material_ui.dart';

import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_text.dart';

/// KPI tile for the admin dashboard.
class AdminStatTile extends StatelessWidget {
  const AdminStatTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.deltaLabel,
    this.deltaPositive = true,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String? deltaLabel;
  final bool deltaPositive;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color muted = theme.colorScheme.onSurface.withValues(alpha: 0.58);

    return AppCard(
      padding: const EdgeInsets.all(18),
      hasShadow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppText(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(color: muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: AppText(
              value,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (deltaLabel != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  deltaPositive ? Icons.trending_up : Icons.trending_down,
                  size: 15,
                  color: deltaPositive
                      ? const Color(0xFF16C7A8)
                      : theme.colorScheme.error,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: AppText(
                    deltaLabel!,
                    style: theme.textTheme.labelSmall?.copyWith(color: muted),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
