import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/gradient_button.dart';
import '../providers/assistant_providers.dart';

/// Where the user connects the real model.
///
/// Demo mode needs nothing, so the sheet leads with that; the key is only a
/// later upgrade and the copy says plainly where it goes and where it does not.
class AssistantSettingsSheet extends ConsumerStatefulWidget {
  const AssistantSettingsSheet({super.key});

  @override
  ConsumerState<AssistantSettingsSheet> createState() =>
      _AssistantSettingsSheetState();
}

class _AssistantSettingsSheetState extends ConsumerState<AssistantSettingsSheet> {
  late final TextEditingController _controller =
      TextEditingController(text: ref.read(assistantApiKeyProvider));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    ref.read(assistantApiKeyProvider.notifier).setKey(_controller.text);
    Navigator.of(context).pop(true);
  }

  void _useDemo() {
    ref.read(assistantApiKeyProvider.notifier).clear();
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool hasKey = ref.watch(assistantApiKeyProvider).isNotEmpty;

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
                  child: Text(
                    'Assistant settings',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(false),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(Icons.auto_awesome, size: 18, color: scheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Demo mode is on by default: layouts come from the '
                      'bundled engine and work offline. Add a key below to let '
                      'OpenAI design the rooms instead.',
                      style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            AppTextField(
              label: 'OpenAI API key',
              hint: 'sk-...',
              controller: _controller,
              obscureText: true,
              prefixIcon: Icons.key_outlined,
            ),
            const SizedBox(height: 10),
            Text(
              'The key stays in memory for this session: it is not saved to '
              'disk, not synced and not sent anywhere except api.openai.com. '
              'For a public deployment put this call behind a server (a '
              'Supabase Edge Function) so the key never reaches the browser.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurface.withValues(alpha: 0.62),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),
            GradientButton(
              label: hasKey ? 'Update key' : 'Connect OpenAI',
              icon: Icons.link,
              onPressed: _save,
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _useDemo,
              icon: const Icon(Icons.offline_bolt_outlined, size: 18),
              label: const Text('Keep using the demo engine'),
            ),
          ],
        ),
      ),
    );
  }
}
