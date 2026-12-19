import 'package:shared_preferences/shared_preferences.dart';

const obligatoryPrayerCount = 5;

class PrayerReminderSettings {
  PrayerReminderSettings({
    required List<bool> enabledPrayers,
    required this.volumePercent,
    required this.defaultMuadhdhinId,
    required List<String> muadhdhinIdsByPrayer,
  }) : enabledPrayers = List.unmodifiable(enabledPrayers),
       muadhdhinIdsByPrayer = List.unmodifiable(muadhdhinIdsByPrayer) {
    if (enabledPrayers.length != obligatoryPrayerCount ||
        muadhdhinIdsByPrayer.length != obligatoryPrayerCount) {
      throw ArgumentError('Prayer settings must contain exactly five prayers.');
    }
    if (volumePercent < 0 || volumePercent > 100) {
      throw RangeError.range(volumePercent, 0, 100, 'volumePercent');
    }
  }

  final List<bool> enabledPrayers;
  final int volumePercent;
  final String defaultMuadhdhinId;
  final List<String> muadhdhinIdsByPrayer;

  bool get anyEnabled => enabledPrayers.any((enabled) => enabled);

  static const _legacyMasterKey = 'prayer_reminders';
  static const _enabledPrefix = 'prayer_reminders_enabled_';
  static const _volumeKey = 'prayer_adhan_volume_percent';
  static const _defaultMuadhdhinKey = 'prayer_adhan_voice';
  static const _prayerMuadhdhinPrefix = 'prayer_adhan_voice_for_';
  static const _voiceMigrationKey = 'prayer_adhan_voice_migrated_v1';

  static Future<PrayerReminderSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final legacyEnabled = prefs.getBool(_legacyMasterKey) ?? false;
    final alreadyMigrated = prefs.getBool(_voiceMigrationKey) ?? false;
    final storedDefault = prefs.getString(_defaultMuadhdhinKey);
    final storedIsLegacyDefault =
        storedDefault == null ||
        storedDefault == 'abdulbasit' ||
        storedDefault == 'attached';
    final migrateOldDefault = !alreadyMigrated && storedIsLegacyDefault;
    final defaultMuadhdhinId = migrateOldDefault
        ? 'naqshabandi'
        : (storedDefault ?? 'naqshabandi');
    if (storedDefault != defaultMuadhdhinId) {
      await prefs.setString(_defaultMuadhdhinKey, defaultMuadhdhinId);
    }
    final muadhdhinIdsByPrayer = List.generate(obligatoryPrayerCount, (index) {
      final stored = prefs.getString('$_prayerMuadhdhinPrefix$index');
      if (stored == null ||
          (migrateOldDefault &&
              (stored == 'abdulbasit' || stored == 'attached'))) {
        return defaultMuadhdhinId;
      }
      return stored;
    }, growable: false);
    for (var index = 0; index < obligatoryPrayerCount; index++) {
      final key = '$_prayerMuadhdhinPrefix$index';
      if (prefs.getString(key) != muadhdhinIdsByPrayer[index]) {
        await prefs.setString(key, muadhdhinIdsByPrayer[index]);
      }
    }
    if (!alreadyMigrated) {
      await prefs.setBool(_voiceMigrationKey, true);
    }
    return PrayerReminderSettings(
      enabledPrayers: List.generate(
        obligatoryPrayerCount,
        (index) => prefs.getBool('$_enabledPrefix$index') ?? legacyEnabled,
        growable: false,
      ),
      volumePercent: (prefs.getInt(_volumeKey) ?? 100).clamp(0, 100),
      defaultMuadhdhinId: defaultMuadhdhinId,
      muadhdhinIdsByPrayer: muadhdhinIdsByPrayer,
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_legacyMasterKey, anyEnabled);
    await prefs.setBool(_voiceMigrationKey, true);
    await prefs.setInt(_volumeKey, volumePercent);
    await prefs.setString(_defaultMuadhdhinKey, defaultMuadhdhinId);
    for (var index = 0; index < obligatoryPrayerCount; index++) {
      await prefs.setBool('$_enabledPrefix$index', enabledPrayers[index]);
      await prefs.setString(
        '$_prayerMuadhdhinPrefix$index',
        muadhdhinIdsByPrayer[index],
      );
    }
  }

  PrayerReminderSettings copyWith({
    List<bool>? enabledPrayers,
    int? volumePercent,
    String? defaultMuadhdhinId,
    List<String>? muadhdhinIdsByPrayer,
  }) => PrayerReminderSettings(
    enabledPrayers: enabledPrayers ?? this.enabledPrayers,
    volumePercent: volumePercent ?? this.volumePercent,
    defaultMuadhdhinId: defaultMuadhdhinId ?? this.defaultMuadhdhinId,
    muadhdhinIdsByPrayer: muadhdhinIdsByPrayer ?? this.muadhdhinIdsByPrayer,
  );
}
