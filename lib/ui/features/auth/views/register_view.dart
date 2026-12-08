import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:booknest/ui/core/widgets/booknest_logo_mark.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Registration screen allowing new readers to set their initial annual goal.
class RegisterView extends ConsumerStatefulWidget {
  /// Creates a [RegisterView].
  const RegisterView({super.key});

  @override
  ConsumerState<RegisterView> createState() => _RegisterViewState();
}

class _RegisterViewState extends ConsumerState<RegisterView> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  int _annualGoal = 24;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final ok = await ref
        .read(authViewModelProvider.notifier)
        .signUp(
          email: _emailController.text,
          password: _passwordController.text,
          displayName: _nameController.text,
          annualGoal: _annualGoal,
        );
    if (ok && mounted) {
      context.go('/dashboard');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final authState = ref.watch(authViewModelProvider);

    return Scaffold(
      backgroundColor: palette.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(24.r),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: palette.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const BookNestLogoMark(size: 36, borderRadius: 9),
                        const SizedBox(width: 10),
                        Text(
                          'BookNest',
                          style: BookNestTypography.serif(
                            fontSize: 18,
                            color: palette.inkPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Start your library',
                      style: BookNestTypography.serif(
                        fontSize: 28,
                        color: palette.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Set up your library account and annual reading goal',
                      style: BookNestTypography.sans(
                        fontSize: 13.5,
                        color: palette.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (authState.infoMessage != null)
                      Semantics(
                        liveRegion: true,
                        container: true,
                        child: Container(
                          key: const ValueKey('register_confirmation_banner'),
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: palette.sage.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: palette.sage.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    LucideIcons.mailCheck,
                                    size: 17,
                                    color: palette.sage,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      authState.infoMessage!,
                                      style: BookNestTypography.sans(
                                        fontSize: 12.5,
                                        color: palette.inkPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  if (authState.pendingConfirmationEmail !=
                                      null)
                                    OutlinedButton.icon(
                                      key: const ValueKey(
                                        'resend_confirmation_btn',
                                      ),
                                      onPressed: authState.isLoading
                                          ? null
                                          : () => ref
                                                .read(
                                                  authViewModelProvider
                                                      .notifier,
                                                )
                                                .resendConfirmationEmail(),
                                      icon: const Icon(
                                        LucideIcons.refreshCw,
                                        size: 14,
                                      ),
                                      label: const Text(
                                        'Resend confirmation email',
                                      ),
                                    ),
                                  FilledButton(
                                    key: const ValueKey(
                                      'confirmation_go_to_login_btn',
                                    ),
                                    onPressed: () {
                                      ref
                                          .read(authViewModelProvider.notifier)
                                          .clearError();
                                      context.go('/login');
                                    },
                                    child: const Text('Go to Sign In'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (authState.errorMessage != null)
                      Semantics(
                        liveRegion: true,
                        container: true,
                        child: Container(
                          key: const ValueKey('register_error_banner'),
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: palette.crimson.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: palette.crimson.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            authState.errorMessage!,
                            style: BookNestTypography.sans(
                              fontSize: 12.5,
                              color: palette.crimson,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    TextField(
                      key: const ValueKey('register_name_input'),
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Display name',
                        prefixIcon: Icon(LucideIcons.user, size: 18),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      key: const ValueKey('register_email_input'),
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email address',
                        prefixIcon: Icon(LucideIcons.mail, size: 18),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      key: const ValueKey('register_password_input'),
                      controller: _passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Password (min 6 characters)',
                        prefixIcon: Icon(LucideIcons.lock, size: 18),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: palette.surfaceTinted,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: palette.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Annual Reading Goal',
                                  style: BookNestTypography.sans(
                                    fontSize: 13.5,
                                    color: palette.inkPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '$_annualGoal books this year',
                                  style: BookNestTypography.sans(
                                    fontSize: 12,
                                    color: palette.inkSecondary,
                                    tabularFigures: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            key: const ValueKey('register_goal_minus'),
                            tooltip: 'Decrease goal',
                            onPressed: _annualGoal > 1
                                ? () => setState(() => _annualGoal -= 1)
                                : null,
                            icon: const Icon(LucideIcons.circleMinus),
                          ),
                          Text(
                            '$_annualGoal',
                            style: BookNestTypography.sans(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: palette.terracotta,
                              tabularFigures: true,
                            ),
                          ),
                          IconButton(
                            key: const ValueKey('register_goal_plus'),
                            tooltip: 'Increase goal',
                            onPressed: _annualGoal < 200
                                ? () => setState(() => _annualGoal += 1)
                                : null,
                            icon: const Icon(LucideIcons.circlePlus),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        key: const ValueKey('register_submit_btn'),
                        onPressed: authState.isLoading ? null : _submit,
                        child: Text(
                          authState.isLoading
                              ? 'Creating account…'
                              : 'Create BookNest Account',
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Center(
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Already have an account?',
                            style: BookNestTypography.sans(
                              fontSize: 13,
                              color: palette.inkSecondary,
                            ),
                          ),
                          TextButton(
                            key: const ValueKey('go_to_login_btn'),
                            onPressed: () {
                              ref
                                  .read(authViewModelProvider.notifier)
                                  .clearError();
                              context.go('/login');
                            },
                            child: const Text('Sign In'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
