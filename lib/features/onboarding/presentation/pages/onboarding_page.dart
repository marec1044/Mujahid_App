import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mujahid/app/router/app_routes.dart';
import 'package:mujahid/app/theme/app_colors.dart';
import 'package:mujahid/features/onboarding/data/onboarding_content.dart';
import 'package:mujahid/features/onboarding/presentation/widgets/splash_decoration.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  static const String _completionKey = 'onboarding_completed';

  final PageController _pageController = PageController();

  int _currentPage = 0;
  bool _isFinishing = false;

  bool get _isLastPage => _currentPage == OnboardingData.pages.length - 1;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finishOnboarding() async {
    if (_isFinishing) return;

    setState(() => _isFinishing = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_completionKey, true);

      if (!mounted) return;

      context.go(AppRoutes.login);
    } catch (_) {
      if (!mounted) return;

      setState(() => _isFinishing = false);

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('حدث خطأ، حاول مرة أخرى.')));
    }
  }

  Future<void> _nextPage() async {
    if (_isFinishing) return;

    if (_isLastPage) {
      await _finishOnboarding();
      return;
    }

    await _pageController.nextPage(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightBackground,
      body: SplashDecoration(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: OnboardingData.pages.length,
                  onPageChanged: (index) {
                    setState(() => _currentPage = index);
                  },
                  itemBuilder: (context, index) {
                    return _buildPage(OnboardingData.pages[index]);
                  },
                ),
              ),

              _buildPageIndicator(),

              const SizedBox(height: 24),

              _buildActionButton(),

              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  // Page Content
  Widget _buildPage(OnboardingContent page) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final screenHeight = MediaQuery.sizeOf(context).height;

    final horizontalPadding = screenWidth < 400 ? 16.0 : 24.0;
    final imageHeight = (screenHeight * 0.30).clamp(160.0, 280.0);
    final titleSize = screenWidth < 400 ? 22.0 : 25.0;

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Image.asset(
                'assets/images/features/auth/logo_text.png',
                width: 76,
                height: 76,
                fit: BoxFit.contain,
              ),
              const SizedBox(height: 16),
              Text(
                page.title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.darkText,
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: titleSize,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                page.subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.secondaryText,
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  height: 1.8,
                ),
              ),
              const SizedBox(height: 16),
              _buildIllustration(page.image, imageHeight),
              const SizedBox(height: 20),
              if (page.highlightText != null)
                _buildHighlight(
                  text: page.highlightText!,
                  icon: page.highlightIcon!,
                ),
              if (page.features.isNotEmpty) _buildFeatures(page.features),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  // Illustration
  Widget _buildIllustration(String imagePath, double height) {
    return Image.asset(
      imagePath,
      height: height,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        return SizedBox(
          height: height,
          child: const Center(child: Icon(Icons.image_not_supported)),
        );
      },
    );
  }

  // Highlight Card
  Widget _buildHighlight({required String text, required IconData icon}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              textAlign: TextAlign.start,
              style: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.darkText,
                height: 1.7,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Feature Items
  Widget _buildFeatures(List<OnboardingFeature> features) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: features.map((feature) {
        return Expanded(child: _FeatureItem(feature: feature));
      }).toList(),
    );
  }

  // Page Indicator
  Widget _buildPageIndicator() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(OnboardingData.pages.length, (index) {
        final isActive = _currentPage == index;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: isActive ? 26 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: isActive ? AppColors.primary : AppColors.border,
            borderRadius: BorderRadius.circular(20),
          ),
        );
      }),
    );
  }

  // Main Action Button
  Widget _buildActionButton() {
    final currentPage = OnboardingData.pages[_currentPage];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: SizedBox(
        width: double.infinity,
        height: 54,
        child: ElevatedButton(
          onPressed: _isFinishing ? null : _nextPage,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.white,
            disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.6),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
          ),
          child: _isFinishing
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.white,
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      currentPage.buttonText,
                      style: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      size: 20,
                      color: AppColors.white,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

// Feature Item
class _FeatureItem extends StatelessWidget {
  const _FeatureItem({required this.feature});

  final OnboardingFeature feature;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppColors.white,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
          ),
          child: Icon(feature.icon, color: AppColors.primary, size: 22),
        ),

        const SizedBox(height: 8),

        Text(
          feature.label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.darkText,
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
