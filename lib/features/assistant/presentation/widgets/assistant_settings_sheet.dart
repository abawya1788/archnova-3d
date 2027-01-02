import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_config.dart';
import '../../../../shared/widgets/gradient_button.dart';
import '../providers/assistant_providers.dart';
import '../../../../shared/widgets/app_text.dart';
import '../../../../core/localization/app_localizations.dart';

/// Explains where layouts come from.
///
/// There is deliberately no field for an API key: the model is called from a
/// Supabase Edge Function, so the key lives in the project's function secrets
/// and never touches the device.
class AssistantSettingsSheet extends ConsumerWidget {
  const AssistantSettingsSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool isDemo = ref.watch(assistantIsDemoProvider);
    final String model = ref.watch(assistantModelProvider);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        22,
        20,
        22,
        22 + MediaQuery.paddingOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.tune, size: 18, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: AppText(
                    'How the assistant works',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: context.tr('Close'),
                  onPressed: () => Navigator.of(context).pop(false),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const _Step(
              icon: Icons.edit_note,
              title: 'You describe the home',
              body:
                  'Arabic or English, in your own words. The brief is parsed '
                  'into a programme of rooms before anything is drawn.',
            ),
            _Step(
              icon: Icons.hub_outlined,
              title: isDemo
                  ? 'The bundled engine draws it'
                  : 'The server draws it',
              body: isDemo
                  ? 'This build runs offline: a deterministic engine on the '
                        'device turns the brief into rooms, doors and windows '
                        'inside your saved boundary.'
                  : 'Your brief travels to the ArchNova AI function on Supabase, '
                        'which calls $model. The model key is a server secret — '
                        'the app never holds it, so there is nothing to leak from '
                        'a phone or a browser.',
            ),
            const _Step(
              icon: Icons.rule,
              title: 'The app checks every plan',
              body:
                  'Rooms that break the building rules, the boundary or the '
                  'coverage limit are rejected and the bundled engine takes '
                  'over, so "Apply to designer" always saves a plan you can '
                  'actually build.',
            ),
            const _Step(
              icon: Icons.calculate_outlined,
              title: 'Prices are computed locally',
              body:
                  'The budget is gross area times the material rates in this '
                  'build, never a number the model made up.',
            ),
            if (isDemo) ...<Widget>[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: scheme.tertiary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.info_outline, size: 18, color: scheme.tertiary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppText(
                        AppConfig.hasSupabaseCredentials
                            ? 'This build is configured for Supabase, but the '
                                  'cloud engine is unavailable, so the bundled '
                                  'engine is running.'
                            : 'This build has no SUPABASE_URL/SUPABASE_KEY, so it '
                                  'always uses the bundled engine. Pass them with '
                                  '--dart-define to switch engines.',
                        style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            GradientButton(
              label: 'Got it',
              icon: Icons.check,
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 16, color: scheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                AppText(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                AppText(
                  body,
                  style: theme.textTheme.bodySmall?.copyWith(
                    height: 1.45,
                    color: scheme.onSurface.withValues(alpha: 0.68),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
