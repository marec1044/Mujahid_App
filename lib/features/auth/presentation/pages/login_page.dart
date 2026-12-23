import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mujahid/app/router/app_routes.dart';
import 'package:mujahid/app/theme/app_colors.dart';
import 'package:mujahid/features/auth/data/datasources/firebase_auth_datasource.dart';
import 'package:mujahid/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:mujahid/features/auth/domain/exceptions/auth_exception.dart';
import 'package:mujahid/features/auth/domain/repositories/auth_repository.dart';
import 'package:mujahid/features/auth/domain/validators/auth_validator.dart';
import 'package:mujahid/features/auth/presentation/widgets/auth_text_field.dart';
import 'package:mujahid/features/auth/presentation/widgets/auth_responsive_scroll.dart';
import 'package:mujahid/features/auth/presentation/widgets/google_g_icon.dart';
import 'package:mujahid/features/onboarding/presentation/widgets/splash_decoration.dart';
import 'package:mujahid/shared/widgets/mujahid_app_logo.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.repository});

  final AuthRepository? repository;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final AuthRepository _authRepository =
      widget.repository ??
      AuthRepositoryImpl(
        dataSource: FirebaseAuthDataSource(
          firebaseAuth: FirebaseAuth.instance,
          googleSignIn: GoogleSignIn.instance,
        ),
      );

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _isGoogleLoading = false;
  bool _submitted = false;
  String? _globalError;

  bool get _isFormValid =>
      AuthValidator.validateEmail(_emailController.text) == null &&
      AuthValidator.validateLoginPassword(_passwordController.text) == null;

  /// Empty-field ("required") errors only appear after a submit attempt;
  /// once the user types, the field revalidates live on every change.
  String? _fieldError(String? error, TextEditingController controller) {
    if (error == null) return null;
    if (!_submitted && controller.text.isEmpty) return null;
    return error;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _showSuccess() {
    if (!mounted) return;
    context.go(AppRoutes.home);
  }

  void _showError(Object error) {
    if (!mounted) return;
    // Debug visibility only — contains no passwords or tokens.
    debugPrint('Login error: $error');
    setState(() {
      _globalError = error is AuthException
          ? error.message
          : 'حدث خطأ غير معروف';
    });
  }

  Future<void> _handleLogin() async {
    setState(() => _submitted = true);
    if (!_isFormValid || _isLoading || _isGoogleLoading) return;

    setState(() {
      _isLoading = true;
      _globalError = null;
    });

    try {
      await _authRepository.loginWithEmail(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      _showSuccess();
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    // Independent loading state: blocks duplicate Google taps only.
    if (_isGoogleLoading || _isLoading) return;

    setState(() {
      _isGoogleLoading = true;
      _globalError = null;
    });

    try {
      await _authRepository.loginWithGoogle();
      _showSuccess();
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _isGoogleLoading = false);
    }
  }

  Widget _errorText(String? message) {
    if (message == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Align(
        alignment: Alignment.centerRight,
        child: Text(
          message,
          style: const TextStyle(
            color: AppColors.error,
            fontSize: 12,
            fontFamily: 'IBMPlexSansArabic',
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final compact =
        MediaQuery.sizeOf(context).height < 900 ||
        MediaQuery.viewInsetsOf(context).bottom > 0;
    final emailError = _fieldError(
      AuthValidator.validateEmail(_emailController.text),
      _emailController,
    );
    final passwordError = _fieldError(
      AuthValidator.validateLoginPassword(_passwordController.text),
      _passwordController,
    );

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SplashDecoration(
        child: SafeArea(
          child: AuthResponsiveScroll(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(height: compact ? 4 : 20),
                MujahidAppLogo(size: compact ? 84 : 120),
                SizedBox(height: compact ? 10 : 28),
                Text(
                  'مرحبًا بك مجددًا',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 30,
                    fontFamily: 'IBMPlexSansArabic',
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'سعداء بعودتك',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.secondaryText,
                    fontSize: 16,
                    fontFamily: 'IBMPlexSansArabic',
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(height: compact ? 16 : 36),
                AuthTextField(
                  controller: _emailController,
                  focusNode: _emailFocus,
                  hintText: 'البريد الإلكتروني',
                  prefixIcon: Icons.person_outline,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  enabled: !_isLoading,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _passwordFocus.requestFocus(),
                ),
                _errorText(emailError),
                SizedBox(height: compact ? 10 : 16),
                AuthTextField(
                  controller: _passwordController,
                  focusNode: _passwordFocus,
                  hintText: 'كلمة المرور',
                  prefixIcon: Icons.lock_outline,
                  suffixIcon: _obscurePassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  enabled: !_isLoading,
                  onToggleVisibility: () {
                    setState(() => _obscurePassword = !_obscurePassword);
                  },
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) {
                    if (_isFormValid && !_isLoading) {
                      _handleLogin();
                    } else {
                      _passwordFocus.unfocus();
                    }
                  },
                ),
                _errorText(passwordError),
                SizedBox(height: compact ? 16 : 30),
                SizedBox(
                  width: double.infinity,
                  height: compact ? 48 : 56,
                  child: ElevatedButton(
                    onPressed: _isLoading || _isGoogleLoading || !_isFormValid
                        ? null
                        : _handleLogin,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.white,
                      disabledBackgroundColor: AppColors.primary.withValues(
                        alpha: .6,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      elevation: 0,
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.white,
                            ),
                          )
                        : const Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.arrow_back_ios_new_rounded,
                                size: 16,
                                color: AppColors.white,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'تسجيل الدخول',
                                style: TextStyle(
                                  color: AppColors.white,
                                  fontSize: 18,
                                  fontFamily: 'IBMPlexSansArabic',
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
                if (_globalError != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.error.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: AppColors.error,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _globalError!,
                            style: const TextStyle(
                              color: AppColors.error,
                              fontSize: 14,
                              fontFamily: 'IBMPlexSansArabic',
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                SizedBox(height: compact ? 14 : 24),
                Row(
                  children: [
                    Expanded(
                      child: Divider(color: AppColors.border, height: 1),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'أو',
                        style: TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 16,
                          fontFamily: 'IBMPlexSansArabic',
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Divider(color: AppColors.border, height: 1),
                    ),
                  ],
                ),
                SizedBox(height: compact ? 14 : 24),
                SizedBox(
                  width: double.infinity,
                  height: compact ? 48 : 56,
                  child: OutlinedButton.icon(
                    onPressed: _isGoogleLoading || _isLoading
                        ? null
                        : _handleGoogleSignIn,
                    icon: _isGoogleLoading
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          )
                        : const GoogleGIcon(size: 20),
                    label: Text(
                      'تسجيل الدخول عبر جوجل',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontSize: 16,
                        fontFamily: 'IBMPlexSansArabic',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.primary,
                      side: BorderSide(
                        color: Theme.of(context).colorScheme.primary,
                        width: 1.5,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: compact ? 14 : 24),
                SizedBox(
                  width: double.infinity,
                  height: compact ? 48 : 56,
                  child: OutlinedButton.icon(
                    onPressed: () => context.push(AppRoutes.register),
                    icon: Icon(
                      Icons.person_add_outlined,
                      color: Theme.of(context).colorScheme.primary,
                      size: 20,
                    ),
                    label: Text(
                      'إنشاء حساب جديد',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontSize: 16,
                        fontFamily: 'IBMPlexSansArabic',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.primary,
                      side: BorderSide(
                        color: Theme.of(context).colorScheme.primary,
                        width: 1.5,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: compact ? 16 : 30),
                GestureDetector(
                  onTap: () => context.push(AppRoutes.resetPassword),
                  child: Text(
                    'نسيت كلمة المرور؟',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontSize: 14,
                      fontFamily: 'IBMPlexSansArabic',
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
