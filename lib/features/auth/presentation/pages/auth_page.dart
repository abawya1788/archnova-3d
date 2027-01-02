import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/app_background.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/gradient_button.dart';
import '../../../../shared/widgets/language_button.dart';
import '../../domain/entities/auth_session.dart';
import '../../data/repositories/mock_auth_repository.dart';
import '../providers/auth_providers.dart';
import '../widgets/auth_brand_panel.dart';
import '../widgets/auth_mode_switch.dart';
import '../widgets/google_sign_in_button.dart';
import '../../../../shared/widgets/app_text.dart';

/// Email/password sign in and sign up screen.
///
/// The form is wired to [AuthController], but the controller uses an in-memory
/// repository in Sprint 1, Supabase in Sprint 2.
class AuthPage extends ConsumerStatefulWidget {
  const AuthPage({super.key});

  @override
  ConsumerState<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends ConsumerState<AuthPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  // Demo credentials are only prefilled while the app runs on mock data.
  final TextEditingController _emailController = TextEditingController(
    text: AppConfig.useMockData ? 'demo@archnova.com' : '',
  );
  final TextEditingController _passwordController = TextEditingController(
    text: AppConfig.useMockData ? 'archnova123' : '',
  );

  bool _isSignUp = false;
  bool _rememberMe = true;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _setMode(bool isSignUp) {
    if (_isSignUp == isSignUp) return;
    setState(() => _isSignUp = isSignUp);
    ref.read(authControllerProvider.notifier).clearError();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final AuthController controller = ref.read(authControllerProvider.notifier);

    if (_isSignUp) {
      await controller.signUp(
        email: _emailController.text,
        password: _passwordController.text,
        fullName: _nameController.text,
      );
    } else {
      await controller.signIn(
        email: _emailController.text,
        password: _passwordController.text,
      );
    }
    // On success the router redirects to the dashboard automatically.
  }

  /// Google OAuth.
  ///
  /// On the web the tab leaves for Google, so the snackbar only fires for the
  /// in-app path (mock builds, mobile) or when the provider rejects the request.
  Future<void> _signInWithGoogle() async {
    FocusScope.of(context).unfocus();
    final AuthController controller = ref.read(authControllerProvider.notifier);
    final bool signedIn = await controller.signInWithGoogle();
    if (!mounted) return;

    final String? error = ref.read(authControllerProvider).errorMessage;
    if (error != null) {
      _showSnack(error);
      controller.clearError();
      return;
    }
    if (!signedIn && !AppConfig.useMockData) {
      _showSnack('Opening Google sign-in…');
    }
  }

  /// Sends the Supabase reset link to whatever is typed in the email field.
  Future<void> _resetPassword() async {
    FocusScope.of(context).unfocus();
    final String message = await ref
        .read(authControllerProvider.notifier)
        .requestPasswordReset(_emailController.text);
    if (!mounted) return;
    _showSnack(message);
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: AppText(message)));
  }

  @override
  Widget build(BuildContext context) {
    final AuthSession session = ref.watch(authControllerProvider);
    final bool isWide = MediaQuery.sizeOf(context).width >= 1000;

    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: isWide
                    ? _buildWideLayout(session)
                    : _buildCompactLayout(session),
              ),
              // Language switch stays reachable before signing in.
              const Positioned(top: 12, right: 16, child: LanguageButton()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWideLayout(AuthSession session) {
    return Row(
      children: [
        Expanded(
          flex: 6,
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: const AuthBrandPanel(),
          ),
        ),
        Expanded(
          flex: 5,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 40),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: _buildForm(session, compact: false),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCompactLayout(AuthSession session) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            children: [
              const AppLogo(
                markSize: 56,
                axis: Axis.vertical,
                subtitle: 'LAND PLANNING STUDIO',
              ),
              const SizedBox(height: 28),
              _buildForm(session, compact: true),
              const SizedBox(height: 20),
              AppText(
                '${AppConfig.appName} · Sprint 11',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface
                      .withValues(alpha: 0.45),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildForm(AuthSession session, {required bool compact}) {
    final ThemeData theme = Theme.of(context);
    final Color muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);

    return AppCard(
      padding: EdgeInsets.all(compact ? 22 : 32),
      hasShadow: true,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!compact) ...[
              const AppLogo(markSize: 44),
              const SizedBox(height: 28),
            ],
            AppText(
              _isSignUp ? 'Create your account' : 'Welcome back',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            AppText(
              _isSignUp
                  ? 'Start planning your land in a couple of minutes.'
                  : 'Sign in to continue designing your projects.',
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
            const SizedBox(height: 24),
            AuthModeSwitch(isSignUp: _isSignUp, onChanged: _setMode),
            const SizedBox(height: 22),
            if (_isSignUp) ...[
              AppTextField(
                label: 'Full name',
                hint: 'Ava Stone',
                controller: _nameController,
                prefixIcon: Icons.person_outline,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                validator: (value) =>
                    Validators.requiredText(value, label: 'Full name'),
              ),
              const SizedBox(height: 16),
            ],
            AppTextField(
              label: 'Email',
              hint: 'you@studio.com',
              controller: _emailController,
              prefixIcon: Icons.alternate_email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              validator: Validators.email,
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Password',
              hint: 'At least 6 characters',
              controller: _passwordController,
              prefixIcon: Icons.lock_outline,
              obscureText: true,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              validator: Validators.password,
              onFieldSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setState(() => _rememberMe = !_rememberMe),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 34,
                          height: 34,
                          child: Checkbox(
                            value: _rememberMe,
                            visualDensity: VisualDensity.compact,
                            onChanged: (value) =>
                                setState(() => _rememberMe = value ?? false),
                          ),
                        ),
                        Flexible(
                          child: AppText(
                            'Remember me',
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                TextButton(
                  onPressed: session.isSubmitting ? null : _resetPassword,
                  child: const AppText('Forgot password?'),
                ),
              ],
            ),
            if (session.errorMessage != null) ...[
              const SizedBox(height: 8),
              _ErrorBanner(message: session.errorMessage!),
              const SizedBox(height: 12),
            ] else
              const SizedBox(height: 6),
            GradientButton(
              label: _isSignUp ? 'Create account' : 'Sign in',
              icon: _isSignUp ? Icons.person_add_alt_1 : Icons.login,
              isLoading: session.isSubmitting,
              onPressed: session.isSubmitting ? null : _submit,
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: AppText(
                    'or continue with',
                    style: theme.textTheme.labelSmall?.copyWith(color: muted),
                  ),
                ),
                const Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: 18),
            GoogleSignInButton(
              isBusy: session.isSubmitting,
              onPressed: _signInWithGoogle,
            ),
            const SizedBox(height: 18),
            Center(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.center,
                children: [
                  AppText(
                    _isSignUp
                        ? 'Already have an account?'
                        : 'New to ArchNova 3D?',
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                  TextButton(
                    onPressed: () => _setMode(!_isSignUp),
                    child: AppText(_isSignUp ? 'Sign in' : 'Create one'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (AppConfig.useMockData)
              _DemoAccountsCard(
                onDemo: session.isSubmitting
                    ? null
                    : () => ref
                          .read(authControllerProvider.notifier)
                          .signInAsDemo(),
                onAdminDemo: session.isSubmitting
                    ? null
                    : () => ref
                          .read(authControllerProvider.notifier)
                          .signInAsDemo(asAdmin: true),
              )
            else
              const _LiveBackendCard(),
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.error.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.error.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, size: 18, color: scheme.error),
          const SizedBox(width: 10),
          Expanded(
            child: AppText(
              message,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: scheme.error, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveBackendCard extends StatelessWidget {
  const _LiveBackendCard();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.accent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(
            Icons.cloud_done_outlined,
            size: 16,
            color: AppColors.accent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: AppText(
              'Connected to Supabase. Sign up with your email — you may need '
              'to confirm the address before the first sign in.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: muted,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DemoAccountsCard extends StatelessWidget {
  const _DemoAccountsCard({this.onDemo, this.onAdminDemo});

  final VoidCallback? onDemo;
  final VoidCallback? onAdminDemo;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.info_outline,
                size: 16,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              AppText(
                'Demo access',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          AppText(
            'Any email works with a 6+ character password. The two accounts '
            'below are ready to use.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: muted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 8),
          _DemoAccountRow(
            icon: Icons.bolt_outlined,
            label: 'User demo',
            email: MockAuthRepository.demoEmail,
            onTap: onDemo,
          ),
          const SizedBox(height: 6),
          _DemoAccountRow(
            icon: Icons.admin_panel_settings_outlined,
            label: 'Admin demo',
            email: MockAuthRepository.adminEmail,
            onTap: onAdminDemo,
          ),
        ],
      ),
    );
  }
}

/// One demo account: what it unlocks, its address, and a one-tap sign in.
class _DemoAccountRow extends StatelessWidget {
  const _DemoAccountRow({
    required this.icon,
    required this.label,
    required this.email,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String email;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);

    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              AppText(
                '$email · ${MockAuthRepository.demoPassword}',
                style: theme.textTheme.labelSmall?.copyWith(color: muted),
              ),
            ],
          ),
        ),
        TextButton(onPressed: onTap, child: const AppText('Sign in')),
      ],
    );
  }
}
