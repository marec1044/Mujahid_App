import '../entities/battle_type.dart';
import '../entities/goal.dart';

/// Hardcoded mapping of each [BattleType] to its associated goals.
///
/// The first 2-3 goals in each list are marked [Goal.isCore] = true — these
/// are the essential goals that must all be completed for the day to count
/// as [DayCompletionState.completed].
List<Goal> getGoalsForBattle(BattleType battleType) {
  switch (battleType) {
    case BattleType.maintainPrayer:
      return [
        const Goal(id: 'jn_prayer_fard', title: 'فروض الصلاة', isCore: true),
        const Goal(
          id: 'jn_prayer_fajr',
          title: 'الاستيقاظ للفجر',
          isCore: true,
        ),
        const Goal(id: 'jn_prayer_quran', title: 'قراءة القرآن', isCore: true),
        const Goal(
          id: 'jn_prayer_sunnah',
          title: 'السنن الرواتب',
          isCore: false,
        ),
        const Goal(
          id: 'jn_prayer_dhikr',
          title: 'الأذكار بعد الصلاة',
          isCore: false,
        ),
      ];
    case BattleType.dailyQuran:
      return [
        const Goal(
          id: 'jn_quran_read',
          title: 'قراءة جزء من القرآن',
          isCore: true,
        ),
        const Goal(
          id: 'jn_quran_reflect',
          title: 'التدبر في الآيات',
          isCore: true,
        ),
        const Goal(
          id: 'jn_quran_tajweed',
          title: 'تجويد القراءة',
          isCore: true,
        ),
        const Goal(
          id: 'jn_quran_memorize',
          title: 'حفظ آية جديدة',
          isCore: false,
        ),
        const Goal(
          id: 'jn_quran_listen',
          title: 'الاستماع للقرآن',
          isCore: false,
        ),
      ];
    case BattleType.quitBadHabit:
      return [
        const Goal(
          id: 'jn_habit_quit',
          title: 'ترك العادة السيئة',
          isCore: true,
        ),
        const Goal(
          id: 'jn_habit_avoid',
          title: 'تجنب محفزات العادة',
          isCore: true,
        ),
        const Goal(
          id: 'hn_habit_replace',
          title: 'استبدال بعادة إيجابية',
          isCore: false,
        ),
        const Goal(
          id: 'jn_habit_track',
          title: 'تسجيل التقدم اليومي',
          isCore: false,
        ),
        const Goal(
          id: 'jn_habit_dua',
          title: 'الدعاء للمساعدة على تركها',
          isCore: false,
        ),
      ];
    case BattleType.reduceSocialMedia:
      return [
        const Goal(
          id: 'jn_social_limit',
          title: 'تقليل وقت وسائل التواصل',
          isCore: true,
        ),
        const Goal(
          id: 'jn_social_no_bed',
          title: 'عدم الاستخدام قبل النوم',
          isCore: true,
        ),
        const Goal(
          id: 'jn_social_alt',
          title: 'استبدال بقراءة أو مفيدة',
          isCore: false,
        ),
        const Goal(
          id: 'jn_social_track',
          title: 'تتبع وقت الشاشة',
          isCore: false,
        ),
        const Goal(
          id: 'jn_social_unfollow',
          title: 'إلغاء متابعة الحسابات غير المفيدة',
          isCore: false,
        ),
      ];
    case BattleType.wakeForFajr:
      return [
        const Goal(
          id: 'jn_fajr_wake',
          title: 'الاستيقاظ لصلاة الفجر',
          isCore: true,
        ),
        const Goal(
          id: 'jn_fajr_pray',
          title: 'أداء صلاة الفجر في الجماعة',
          isCore: true,
        ),
        const Goal(id: 'jn_fajr_adhkar', title: 'أذكار الصباح', isCore: false),
        const Goal(
          id: 'jn_fajr_sleep_early',
          title: 'النوم مبكراً',
          isCore: false,
        ),
        const Goal(id: 'jn_fajr_alarm', title: 'ضبط منبه الفجر', isCore: false),
      ];
    case BattleType.morningEveningAdhkar:
      return [
        const Goal(
          id: 'jn_adhkar_morning',
          title: 'أذكار الصباح',
          isCore: true,
        ),
        const Goal(
          id: 'jn_adhkar_evening',
          title: 'أذكار المساء',
          isCore: true,
        ),
        const Goal(id: 'jn_adhkar_sleep', title: 'أذكار النوم', isCore: false),
        const Goal(
          id: 'jn_adhkar_wudu',
          title: 'الوضوء قبل الأذكار',
          isCore: false,
        ),
        const Goal(
          id: 'jn_adhkar_reflect',
          title: 'التدبر في معاني الأذكار',
          isCore: false,
        ),
      ];
    case BattleType.stopWastingTime:
      return [
        const Goal(
          id: 'jn_time_plan',
          title: 'تخطيط اليوم مسبقاً',
          isCore: true,
        ),
        const Goal(
          id: 'jn_time_focus',
          title: 'التركيز على المهام المهمة',
          isCore: true,
        ),
        const Goal(
          id: 'jn_time_break',
          title: 'تجنب التصفح بلا هدف',
          isCore: false,
        ),
        const Goal(id: 'jn_time_log', title: 'تسجيل وقت الضياع', isCore: false),
        const Goal(
          id: 'jn_time_productive',
          title: 'إنجاز مهمة منتجة واحدة على الأقل',
          isCore: false,
        ),
      ];
    case BattleType.followSunnah:
      return [
        const Goal(
          id: 'jn_sunnah_prayer',
          title: 'صلاة السنن الرواتب',
          isCore: true,
        ),
        const Goal(
          id: 'jn_sunnah_miswak',
          title: 'استخدام السواك',
          isCore: true,
        ),
        const Goal(
          id: 'jn_sunnah_sleep',
          title: 'النوم على الجانب الأيمن',
          isCore: false,
        ),
        const Goal(
          id: 'jn_sunnah_dua',
          title: 'الدعاء عند دخول المنزل',
          isCore: false,
        ),
        const Goal(
          id: 'jn_sunnah_smile',
          title: 'ابتسامة في وجه أخيك',
          isCore: false,
        ),
      ];
  }
}
