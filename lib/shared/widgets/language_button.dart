import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/localization/app_language.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/localization/language_provider.dart';
import 'app_text.dart';

/// Arabic/English toggle shown in every page header.
///
/// The label always names the language the tap switches to, in that language's
/// own script: `العربية` while the app is English, `English` while it is Arabic.
class LanguageButton extends ConsumerWidget {
  const LanguageButton({super.key, this.compact = false});

  /// Icon-only on tight headers (phone app bars).
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLanguage language = ref.watch(languageProvider);
    final String tooltip = context.tr(
      language.isArabic ? 'Switch to English' : 'Switch to Arabic',
    );

    void toggle() => ref.read(languageProvider.notifier).toggle();

    if (compact) {
      return IconButton(
        onPressed: toggle,
        tooltip: tooltip,
        icon: const Icon(Icons.translate),
      );
    }

    return Tooltip(
      message: tooltip,
      child: OutlinedButton.icon(
        onPressed: toggle,
        icon: const Icon(Icons.translate, size: 16),
        label: AppText(language.toggledLabel),
        style: OutlinedButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          foregroundColor: Theme.of(context).colorScheme.onSurface,
          side: BorderSide(color: Theme.of(context).colorScheme.outline),
        ),
      ),
    );
  }
}
