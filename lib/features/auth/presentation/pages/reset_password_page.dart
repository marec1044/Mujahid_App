import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mujahid/app/router/app_routes.dart';
import 'package:mujahid/app/theme/app_colors.dart';
import 'package:mujahid/shared/navigation/app_back_navigation.dart';
import 'package:mujahid/features/auth/data/datasources/firebase_auth_datasource.dart';
import 'package:mujahid/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:mujahid/features/auth/domain/exceptions/auth_exception.dart';
import 'package:mujahid/features/auth/domain/validators/auth_validator.dart';
import 'package:mujahid/features/auth/presentation/widgets/auth_responsive_scroll.dart';
import 'package:mujahid/features/onboarding/presentation/widgets/splash_decoration.dart';
import 'package:mujahid/shared/widgets/mujahid_app_logo.dart';

class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key});

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final AuthRepositoryImpl _authRepository = AuthRepositoryImpl(
    dataSource: FirebaseAuthDataSource(
      firebaseAuth: FirebaseAuth.instance,
      googleSignIn: GoogleSignIn.instance,
    ),
  );

  final _emailController = TextEditingController();

  bool _isLoading = false;
  bool _submitted = false;
  String? _globalError;
  String? _successMessage;

  /// The "required" error only shows after a submit attempt; once the user
  /// types, the field revalidates live on every change.
  String? get _emailError {
    final error = AuthValidator.validateEmail(_emailController.text);
    if (error == null) return null;
    if (!_submitted && _emailController.text.isEmpty) return null;
    return error;
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _handleSendResetLink() async {
    setState(() {
      _submitted = true;
      _globalError = null;
      _successMessage = null;
    });

    final emailError = AuthValidator.validateEmail(_emailController.text);
    if (emailError != null || _isLoading) return;

    setState(() => _isLoading = true);

    try {
      await _authRepository.sendPasswordResetEmail(
        email: _emailController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _successMessage =
            'تم إرسال رابط استعادة كلمة المرور إلى بريدك الإلكتروني';
      });
    } catch (e) {
      debugPrint('Password reset error: $e');
      if (!mounted) return;
      setState(() {
        _globalError = e is AuthException ? e.message : 'حدث خطأ غير معروف';
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact =
        MediaQuery.sizeOf(context).height < 900 ||
        MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      backgroundColor: AppColors.lightBackground,
      body: SplashDecoration(
        child: SafeArea(
          child: AuthResponsiveScroll(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Back arrow top left
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () =>
                            appBack(context, fallbackLocation: AppRoutes.login),
                        child: const Directionality(
                          textDirection: TextDirection.ltr,
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: AppColors.primary,
                            size: 22,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                // Logo
                MujahidAppLogo(size: compact ? 76 : 108),
                SizedBox(height: compact ? 10 : 20),
                // Title
                const Text(
                  'استعادة كلمة المرور',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.darkText,
                    fontSize: 28,
                    fontFamily: 'IBMPlexSansArabic',
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 12),
                // Subtitle
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 40),
                  child: Text(
                    'أدخل بريدك الإلكتروني أو رقم هاتفك أو أي بيانات أخرى لاستعادة كلمة المرور',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 15,
                      fontFamily: 'IBMPlexSansArabic',
                      fontWeight: FontWeight.w500,
                      height: 1.5,
                    ),
                  ),
                ),
                SizedBox(height: compact ? 14 : 28),
                // Email / phone field with envelope icon
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: TextFormField(
                    controller: _emailController,
                    enabled: !_isLoading,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _handleSendResetLink(),
                    style: const TextStyle(
                      color: AppColors.darkText,
                      fontFamily: 'IBMPlexSansArabic',
                      fontWeight: FontWeight.w600,
                    ),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'البريد الإلكتروني أو رقم الهاتف',
                      hintStyle: TextStyle(
                        color: AppColors.secondaryText,
                        fontFamily: 'IBMPlexSansArabic',
                        fontWeight: FontWeight.w500,
                      ),
                      suffixIcon: const Icon(
                        Icons.email_outlined,
                        color: AppColors.primary,
                        size: 22,
                      ),
                      filled: true,
                      fillColor: AppColors.lightBackground,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 18,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: AppColors.border,
                          width: 1,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: AppColors.border,
                          width: 1,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: AppColors.primary,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
                if (_emailError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6, left: 24, right: 24),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        _emailError!,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 12,
                          fontFamily: 'IBMPlexSansArabic',
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                SizedBox(height: compact ? 14 : 28),
                // Send link button (لازق في الانبوت بمسافة صغيرة ومناسبة)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: SizedBox(
                    width: double.infinity,
                    height: compact ? 48 : 56,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _handleSendResetLink,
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
                          : const Text(
                              'إرسال الرابط',
                              style: TextStyle(
                                color: AppColors.white,
                                fontSize: 18,
                                fontFamily: 'IBMPlexSansArabic',
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                ),
                if (_successMessage != null || _globalError != null)
                  Padding(
                    padding: const EdgeInsets.only(
                      top: 16,
                      left: 24,
                      right: 24,
                    ),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _successMessage != null
                            ? AppColors.primary.withValues(alpha: 0.08)
                            : AppColors.error.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _successMessage != null
                              ? AppColors.primary.withValues(alpha: 0.3)
                              : AppColors.error.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _successMessage != null
                                ? Icons.check_circle_outline
                                : Icons.error_outline,
                            color: _successMessage != null
                                ? AppColors.primary
                                : AppColors.error,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _successMessage ?? _globalError!,
                              style: TextStyle(
                                color: _successMessage != null
                                    ? AppColors.darkText
                                    : AppColors.error,
                                fontSize: 14,
                                fontFamily: 'IBMPlexSansArabic',
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                // Bottom illustration ثابتة في الأسفل تماماً كما في التصميم الأصلي
                SizedBox(height: compact ? 8 : 20),
                Image.asset(
                  'assets/images/features/auth/illustration_7.png',
                  width: double.infinity,
                  height: compact ? 110 : 220,
                  fit: BoxFit.contain,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
