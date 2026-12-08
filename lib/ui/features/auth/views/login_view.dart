import 'package:booknest/app/providers/app_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:booknest/ui/core/widgets/booknest_logo_mark.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Editorial sign-in screen for existing BookNest readers.
class LoginView extends ConsumerStatefulWidget {
  /// Creates a [LoginView].
  const LoginView({super.key});

  @override
  ConsumerState<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends ConsumerState<LoginView> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final ok = await ref
        .read(authViewModelProvider.notifier)
        .signIn(
          email: _emailController.text,
          password: _passwordController.text,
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
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: palette.border),
                  boxShadow: Theme.of(context).brightness == Brightness.light
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 24,
                            offset: const Offset(0, 8),
                          ),
                        ]
                      : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const BookNestLogoMark(size: 48, borderRadius: 12),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'BookNest',
                                style: BookNestTypography.serif(
                                  fontSize: 22,
                                  color: palette.inkPrimary,
                                ),
                              ),
                              Text(
                                'Personal Reading & Library',
                                style: BookNestTypography.sans(
                                  fontSize: 12,
                                  color: palette.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Sign in to BookNest',
                      style: BookNestTypography.serif(
                        fontSize: 28,
                        color: palette.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Sync your personal library, reading progress, and notes',
                      style: BookNestTypography.sans(
                        fontSize: 13.5,
                        color: palette.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 22),
                    if (authState.errorMessage != null)
                      Semantics(
                        liveRegion: true,
                        container: true,
                        child: Container(
                          key: const ValueKey('login_error_banner'),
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
                      key: const ValueKey('login_email_input'),
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email address',
                        prefixIcon: Icon(LucideIcons.mail, size: 18),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      key: const ValueKey('login_password_input'),
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      onSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(LucideIcons.lock, size: 18),
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword
                              ? 'Show password'
                              : 'Hide password',
                          icon: Icon(
                            _obscurePassword
                                ? LucideIcons.eye
                                : LucideIcons.eyeOff,
                            size: 18,
                          ),
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        key: const ValueKey('login_submit_btn'),
                        onPressed: authState.isLoading ? null : _submit,
                        child: Text(
                          authState.isLoading ? 'Signing in…' : 'Sign In',
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (!kIsWeb) ...[
                      Center(
                        child: TextButton(
                          key: const ValueKey('continue_offline_btn'),
                          onPressed: authState.isLoading
                              ? null
                              : () => ref
                                    .read(authViewModelProvider.notifier)
                                    .continueOffline(),
                          child: const Text('Continue offline (local device)'),
                        ),
                      ),
                      const SizedBox(height: 4),
                    ],
                    Center(
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'New to BookNest?',
                            style: BookNestTypography.sans(
                              fontSize: 13,
                              color: palette.inkSecondary,
                            ),
                          ),
                          TextButton(
                            key: const ValueKey('go_to_register_btn'),
                            onPressed: () {
                              ref
                                  .read(authViewModelProvider.notifier)
                                  .clearError();
                              context.go('/register');
                            },
                            child: const Text('Create account'),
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
