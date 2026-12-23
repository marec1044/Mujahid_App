import 'package:flutter/material.dart';

abstract final class AppColors {
  // ── Brand ──────────────────────────────────────────────
  static const primary = Color(
    0xFF0B4B4A,
  ); // Mujahid Teal (أيقونات وأزرار الوضع الفاتح)
  static const gold = Color(0xFFF4C928);
  static const white = Color(0xFFFFFFFF);
  static const danger = Color(0xFFC62828); // الحذف (فاتح)
  static const dangerDark = Color(0xFFE57373); // الحذف (داكن)

  // ── Status ─────────────────────────────────────────────
  // Kept from the feature branch: Journey uses success and auth uses error.
  static const Color error = Color(0xFFD32F2F);
  static const Color success = Color(0xFF4CAF50);
  static const Color warning = Color(0xFFFFB74D);

  // ── Light mode ─────────────────────────────────────────
  static const pearlWhite = Color(0xFFF8F9F8); // الأبيض اللؤلؤي (بدل الكريمي)
  static const coolLightGray = Color(0xFFE9EEED); // الحدود والفواصل
  static const lightBackground = Color(0xFFFAFBF9);
  static const border = coolLightGray;
  static const darkText = Color(0xFF173D3C);
  static const mutedText = Color(0xFF5E7774); // نص ثانوي في الوضع الفاتح
  static const iconBackground = Color(0xFFE4EEEE);
  static const softSurface = Color(0xFFF3F7F6);

  // ── Dark mode ──────────────────────────────────────────
  static const darkBackground = Color(0xFF0D1C1C); // خلفية الشاشة
  static const cardTeal = Color(0xFF152E2D); // البطاقات والحقول
  static const darkElevated = Color(0xFF1C3A39); // عناصر مرتفعة/أزرار ثانوية
  static const darkBorder = Color(0xFF2A4846); // حدود وفواصل
  static const primaryDark = Color(0xFF23857B); // تيل أفتح ليظهر على الداكن
  static const darkOnSurface = Color(0xFFE8F0EE); // نص رئيسي (لؤلؤي مخضرّ)
  static const secondaryText = Color(0xFF9DB5B0); // نص ثانوي

  // ── قديم: أُبقي لأي ملف آخر يستخدمه ───────────────────
  static const sand = Color(0xFFE7D4AC);
}
