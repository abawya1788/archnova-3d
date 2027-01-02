import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/widgets/app_text.dart';

/// "Continue with Google" button backed by Supabase OAuth.
///
/// The provider must be enabled in the Supabase dashboard (see README) before
/// the button can complete; until then Supabase answers with a configuration
/// error that the auth controller surfaces as a snackbar.
class GoogleSignInButton extends StatelessWidget {
  const GoogleSignInButton({
    super.key,
    required this.onPressed,
    this.isBusy = false,
  });

  final VoidCallback onPressed;

  /// Shows a spinner and blocks double taps while the flow is in flight.
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: OutlinedButton(
        onPressed: isBusy ? null : onPressed,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isBusy)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              )
            else
              SvgPicture.asset(
                'assets/svg/google_logo.svg',
                width: 20,
                height: 20,
              ),
            const SizedBox(width: 12),
            Flexible(
              child: AppText(
                'Continue with Google',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
