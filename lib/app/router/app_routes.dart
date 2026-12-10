abstract final class AppRoutes {
  static const home = '/';
  static const settings = '/settings';
  static const prayer = '/prayer';
  static const quran = '/quran';
  static const adhkar = '/adhkar';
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
  static const privacy = '/privacy';
  static const smartDetection = '/smart-detection';
  static const intelligentReminders = '/intelligent-reminders';
  static const aiAssistant = '/ai-assistant';
  static const goodDeeds = '/good-deeds';
  static const fajrCompanions = '/fajr-companions';

  // Authentication
  static const login = '/login';
  static const register = '/register';
  static const resetPassword = '/reset-password';
  static const onboarding = '/onboarding';
}
