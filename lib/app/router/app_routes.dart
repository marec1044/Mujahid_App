abstract final class AppRoutes {
  static const root = '/';
  static const splash = '/splash';
  static const home = '/home';
  static const settings = '/settings';
  static const prayer = '/prayer';
  static const prayerAdherence = '/prayer/adherence';
  static const qibla = '/qibla';
  static const quran = '/quran';
  static const adhkar = '/adhkar';
  static const hadith = '/hadith';
  static const hadithDetail = '/hadith/:hadithId';
  static const adhkarSessionPattern = '/adhkar/:categoryId';
  static const adhkarDhikrPattern = '/adhkar/:categoryId/dhikr/:index';
  static const adhkarCompletePattern = '/adhkar/:categoryId/complete';

  static String adhkarSession(String categoryId) => '/adhkar/$categoryId';
  static String adhkarDhikr(String categoryId, int index) =>
      '/adhkar/$categoryId/dhikr/$index';
  static String adhkarComplete(String categoryId) =>
      '/adhkar/$categoryId/complete';
  static const journey = '/journey';
  static const challenge = '/challenge';
  static const musicChallenge = '/music-challenge';
  static const challengeDaily = '/challenge-daily';
  static const challengeComplete = '/challenge-complete';
  static const privacy = '/privacy';
  static const smartDetection = '/smart-detection';
  static const intelligentReminders = '/intelligent-reminders';
  static const intelligentRemindersInfo = '/settings/intelligent-reminders';
  static const aiAssistant = '/ai-assistant';
  static const goodDeeds = '/good-deeds';
  static const fajrCompanions = '/fajr-companions';

  // Journey (جاهد نفسك)
  static const journeyHome = '/journey-home';
  static const battleSelection = '/battle-selection';
  static const journeyProgressHistory = '/journey-progress-history';

  // Authentication
  static const login = '/login';
  static const register = '/register';
  static const resetPassword = '/reset-password';
  static const onboarding = '/onboarding';
}
