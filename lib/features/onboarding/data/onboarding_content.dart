import 'package:flutter/material.dart';

class OnboardingFeature {
  const OnboardingFeature({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

class OnboardingContent {
  const OnboardingContent({
    required this.title,
    required this.subtitle,
    required this.image,
    required this.features,
    this.highlightText,
    this.highlightIcon,
    this.buttonText = 'متابعة',
  });

  final String title;
  final String subtitle;
  final String image;
  final List<OnboardingFeature> features;
  final String? highlightText;
  final IconData? highlightIcon;
  final String buttonText;
}

abstract final class OnboardingData {
  static const List<OnboardingContent> pages = [
    // 1. البداية
    OnboardingContent(
      title: 'رحلتك تبدأ بخطوة',
      subtitle: 'مُجاهِد رفيق دربك في عبادتك، ومجاهدة نفسك، وبناء مستقبل أفضل.',
      image: 'assets/images/features/auth/illustration_1.png',
      highlightText: 'كل خطوة خير، تقرّبك',
      highlightIcon: Icons.auto_awesome_rounded,
      buttonText: 'ابدأ رحلتك',
      features: [],
    ),

    // 2. الخير
    OnboardingContent(
      title: 'رفيق يعينك على الخير',
      subtitle: 'استعن بمساعد مُجاهِد الذكي، واكتشف فرص التطوع والخير من حولك.',
      image: 'assets/images/features/auth/illustration_5.png',
      features: [
        OnboardingFeature(icon: Icons.eco_outlined, label: 'فرص التطوع'),
        OnboardingFeature(
          icon: Icons.auto_awesome_rounded,
          label: 'مساعد مُجاهِد الذكي',
        ),
      ],
    ),

    // 3. الصحبة
    OnboardingContent(
      title: 'لا تجعل الفجر رحلة وحدك',
      subtitle:
          'انضم إلى صحبة الفجر، وتواصل مع أصدقائك، واستفد من تنبيهات ومكالمات الإيقاظ.',
      image: 'assets/images/features/auth/illustration_4.png',
      features: [
        OnboardingFeature(
          icon: Icons.phone_in_talk_outlined,
          label: 'مكالمات الإيقاظ',
        ),
        OnboardingFeature(icon: Icons.groups_outlined, label: 'صحبة الفجر'),
        OnboardingFeature(
          icon: Icons.wb_sunny_outlined,
          label: 'تنبيهات الفجر',
        ),
      ],
    ),

    // 4. المجاهدة
    OnboardingContent(
      title: 'جاهد نفسك، وتغلّب على عاداتك',
      subtitle: 'اختر معركتك، وحدد أهدافك، وخض التحديات، وتابع تقدمك.',
      image: 'assets/images/features/auth/illustration_3.png',
      highlightText:
          'يكتشف مُجاهِد تشغيل الموسيقى ويقترح استبدالها بتلاوة من القرآن الكريم.',
      highlightIcon: Icons.music_note_rounded,
      features: [],
    ),

    // 5. العبادة
    OnboardingContent(
      title: 'عبادتك أقرب، أينما كنت',
      subtitle:
          'تابع صلاتك، واعرف القبلة، واقرأ القرآن، واستمع للقراء، وحافظ على أذكارك وختمتك.',
      image: 'assets/images/features/auth/illustration_2.png',
      buttonText: 'ابدأ رحلتك',
      features: [
        OnboardingFeature(
          icon: Icons.menu_book_rounded,
          label: 'القرآن الكريم',
        ),
        OnboardingFeature(icon: Icons.mosque_outlined, label: 'مواقيت الصلاة'),
        OnboardingFeature(
          icon: Icons.auto_awesome_outlined,
          label: 'القبلة والأذكار',
        ),
      ],
    ),
  ];
}
