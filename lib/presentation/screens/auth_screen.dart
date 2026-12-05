import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../providers/di_providers.dart';
import '../viewmodels/auth_viewmodel.dart';
import 'main_shell_screen.dart';

enum AuthMode { login, signUp }

/// Combined Login & Sign Up Screen with Material 3 styling,
/// form validation, password visibility toggles, and Guest mode fallback.
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({
    super.key,
    this.initialMode = AuthMode.login,
  });

  final AuthMode initialMode;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  late AuthMode _mode;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  void _switchMode(AuthMode mode) {
    if (_mode == mode) return;
    ref.read(authViewModelProvider.notifier).clearError();
    _formKey.currentState?.reset();
    setState(() {
      _mode = mode;
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final authVm = ref.read(authViewModelProvider.notifier);
    final success = _mode == AuthMode.login
        ? await authVm.signIn(
            email: _emailCtrl.text.trim(),
            password: _passwordCtrl.text,
          )
        : await authVm.signUp(
            fullName: _nameCtrl.text.trim(),
            email: _emailCtrl.text.trim(),
            password: _passwordCtrl.text,
          );

    if (success && mounted) {
      _enterApp();
    }
  }

  Future<void> _continueAsGuest() async {
    FocusScope.of(context).unfocus();
    final success =
        await ref.read(authViewModelProvider.notifier).continueAsGuest();
    if (success && mounted) {
      _enterApp();
    }
  }

  void _enterApp() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const MainShellScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authViewModelProvider);
    final firebaseSync = ref.watch(firebaseSyncServiceProvider);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isSignUp = _mode == AuthMode.signUp;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              scheme.primaryContainer.withValues(alpha: 0.55),
              scheme.surface,
              scheme.secondaryContainer.withValues(alpha: 0.40),
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Brand Identity Header
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: scheme.primary.withValues(alpha: 0.28),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.memory_rounded,
                        size: 38,
                        color: scheme.onPrimary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppConstants.appName,
                      style: textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isSignUp
                          ? 'Create your adaptive intelligence account'
                          : 'Sign in to continue to your context workspace',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Auth Card
                    Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                        side: BorderSide(
                          color: scheme.outlineVariant.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SegmentedButton<AuthMode>(
                                segments: const [
                                  ButtonSegment<AuthMode>(
                                    value: AuthMode.login,
                                    icon: Icon(Icons.login_rounded, size: 18),
                                    label: Text('Log In'),
                                  ),
                                  ButtonSegment<AuthMode>(
                                    value: AuthMode.signUp,
                                    icon: Icon(
                                      Icons.person_add_alt_1_rounded,
                                      size: 18,
                                    ),
                                    label: Text('Sign Up'),
                                  ),
                                ],
                                selected: {_mode},
                                onSelectionChanged: authState.isLoading
                                    ? null
                                    : (selection) =>
                                        _switchMode(selection.first),
                              ),
                              const SizedBox(height: 20),

                              if (authState.errorMessage != null) ...[
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: scheme.errorContainer,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.error_outline_rounded,
                                        size: 20,
                                        color: scheme.onErrorContainer,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          authState.errorMessage!,
                                          style: textTheme.bodySmall?.copyWith(
                                            color: scheme.onErrorContainer,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],

                              if (isSignUp) ...[
                                TextFormField(
                                  key: const Key('auth_name_field'),
                                  controller: _nameCtrl,
                                  textInputAction: TextInputAction.next,
                                  textCapitalization: TextCapitalization.words,
                                  enabled: !authState.isLoading,
                                  decoration: _inputDecoration(
                                    context,
                                    label: 'Full Name',
                                    hint: 'Alex Rivera',
                                    icon: Icons.person_outline_rounded,
                                  ),
                                  validator: (value) {
                                    if (!isSignUp) return null;
                                    final v = value?.trim() ?? '';
                                    if (v.length < 2) {
                                      return 'Enter your full name (at least 2 characters)';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 14),
                              ],

                              TextFormField(
                                key: const Key('auth_email_field'),
                                controller: _emailCtrl,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autocorrect: false,
                                enabled: !authState.isLoading,
                                decoration: _inputDecoration(
                                  context,
                                  label: 'Email Address',
                                  hint: 'you@example.com',
                                  icon: Icons.email_outlined,
                                ),
                                validator: (value) {
                                  final v = value?.trim() ?? '';
                                  if (v.isEmpty) {
                                    return 'Email address is required';
                                  }
                                  final valid = RegExp(
                                    r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                  ).hasMatch(v);
                                  if (!valid) {
                                    return 'Enter a valid email address';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),

                              TextFormField(
                                key: const Key('auth_password_field'),
                                controller: _passwordCtrl,
                                obscureText: _obscurePassword,
                                textInputAction: isSignUp
                                    ? TextInputAction.next
                                    : TextInputAction.done,
                                enabled: !authState.isLoading,
                                onFieldSubmitted: isSignUp ? null : (_) => _submit(),
                                decoration: _inputDecoration(
                                  context,
                                  label: 'Password',
                                  hint: 'At least 6 characters',
                                  icon: Icons.lock_outline_rounded,
                                  suffixIcon: IconButton(
                                    tooltip: _obscurePassword
                                        ? 'Show password'
                                        : 'Hide password',
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                    onPressed: () => setState(
                                      () => _obscurePassword = !_obscurePassword,
                                    ),
                                  ),
                                ),
                                validator: (value) {
                                  final v = value ?? '';
                                  if (v.isEmpty) {
                                    return 'Password is required';
                                  }
                                  if (v.length < 6) {
                                    return 'Password must be at least 6 characters';
                                  }
                                  return null;
                                },
                              ),

                              if (isSignUp) ...[
                                const SizedBox(height: 14),
                                TextFormField(
                                  key: const Key('auth_confirm_password_field'),
                                  controller: _confirmPasswordCtrl,
                                  obscureText: _obscureConfirmPassword,
                                  textInputAction: TextInputAction.done,
                                  enabled: !authState.isLoading,
                                  onFieldSubmitted: (_) => _submit(),
                                  decoration: _inputDecoration(
                                    context,
                                    label: 'Confirm Password',
                                    hint: 'Re-enter your password',
                                    icon: Icons.verified_user_outlined,
                                    suffixIcon: IconButton(
                                      tooltip: _obscureConfirmPassword
                                          ? 'Show password'
                                          : 'Hide password',
                                      icon: Icon(
                                        _obscureConfirmPassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                      ),
                                      onPressed: () => setState(
                                        () => _obscureConfirmPassword =
                                            !_obscureConfirmPassword,
                                      ),
                                    ),
                                  ),
                                  validator: (value) {
                                    if (!isSignUp) return null;
                                    if (value != _passwordCtrl.text) {
                                      return 'Passwords do not match';
                                    }
                                    return null;
                                  },
                                ),
                              ],

                              const SizedBox(height: 20),

                              FilledButton(
                                key: const Key('auth_submit_button'),
                                onPressed: authState.isLoading ? null : _submit,
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(48),
                                ),
                                child: authState.isLoading
                                    ? SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          color: scheme.onPrimary,
                                        ),
                                      )
                                    : Text(
                                        isSignUp ? 'Create Account' : 'Log In',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                        ),
                                      ),
                              ),

                              const SizedBox(height: 12),

                              Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    isSignUp
                                        ? 'Already have an account?'
                                        : "Don't have an account?",
                                    style: textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  TextButton(
                                    key: const Key('auth_toggle_link'),
                                    onPressed: authState.isLoading
                                        ? null
                                        : () => _switchMode(
                                              isSignUp
                                                  ? AuthMode.login
                                                  : AuthMode.signUp,
                                            ),
                                    child: Text(
                                      isSignUp ? 'Log In' : 'Sign Up',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 6),
                                child: Row(
                                  children: [
                                    Expanded(child: Divider()),
                                    Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      child: Text(
                                        'OR',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                    ),
                                    Expanded(child: Divider()),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),

                              OutlinedButton.icon(
                                key: const Key('auth_guest_button'),
                                onPressed:
                                    authState.isLoading ? null : _continueAsGuest,
                                icon: const Icon(Icons.explore_outlined),
                                label: const Text('Continue as Guest'),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(46),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          firebaseSync.isAvailable
                              ? Icons.cloud_done_outlined
                              : Icons.storage_rounded,
                          size: 15,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          firebaseSync.isAvailable
                              ? 'Firebase Auth Connected'
                              : 'Local Session Storage Ready',
                          style: textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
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

  InputDecoration _inputDecoration(
    BuildContext context, {
    required String label,
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
    );
  }
}
