import '../entities/battle_type.dart';

/// Display-oriented extensions on [BattleType].
extension BattleTypeDisplay on BattleType {
  /// Arabic user-facing label for this battle type.
  String get arabicLabel {
    switch (this) {
      case BattleType.maintainPrayer:
        return 'أحافظ على الصلاة';
      case BattleType.dailyQuran:
        return 'أقرأ قرآنًا يوميًا';
      case BattleType.quitBadHabit:
        return 'أترك عادة سيئة';
      case BattleType.reduceSocialMedia:
        return 'أقلل السوشيال ميديا';
      case BattleType.wakeForFajr:
        return 'أستيقظ للفجر';
      case BattleType.morningEveningAdhkar:
        return 'أحافظ على أذكار الصباح والمساء';
      case BattleType.stopWastingTime:
        return 'أترك تضييع الوقت';
      case BattleType.followSunnah:
        return 'ألتزم بالسنن';
    }
  }

  /// Optional short subtitle describing what the battle is about.
  String get arabicSubtitle {
    switch (this) {
      case BattleType.maintainPrayer:
        return 'الصلاة في وقتها، يوميًا';
      case BattleType.dailyQuran:
        return 'قراءة جزء من القرآن كل يوم';
      case BattleType.quitBadHabit:
        return 'التخلص من عادة تؤثر على إيمانك';
      case BattleType.reduceSocialMedia:
        return 'تقليل وقت استخدام وسائل التواصل';
      case BattleType.wakeForFajr:
        return 'الاستيقاظ لصلاة الفجر في وقتها';
      case BattleType.morningEveningAdhkar:
        return 'أذكار الصباح والمساء يومياً';
      case BattleType.stopWastingTime:
        return 'استثمار الوقت فيما ينفعك';
      case BattleType.followSunnah:
        return 'اتبع سنة النبي صلى الله عليه وسلم';
    }
  }
}
