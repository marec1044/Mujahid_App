import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/prayer/data/prayer_reminder_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('defaults to silent reminders with the Naqshabandi voice', () async {
    final settings = await PrayerReminderSettings.load();

    expect(settings.enabledPrayers, [false, false, false, false, false]);
    expect(settings.anyEnabled, isFalse);
    expect(settings.volumePercent, 100);
    expect(settings.defaultMuadhdhinId, 'naqshabandi');
    expect(settings.muadhdhinIdsByPrayer, [
      'naqshabandi',
      'naqshabandi',
      'naqshabandi',
      'naqshabandi',
      'naqshabandi',
    ]);
  });

  test(
    'save and load round-trip keeps Abdulbasit as the default voice',
    () async {
      final settings = PrayerReminderSettings(
        enabledPrayers: [true, false, true, false, true],
        volumePercent: 42,
        defaultMuadhdhinId: 'abdulbasit',
        muadhdhinIdsByPrayer: [
          'nasser',
          'abdulbasit',
          'mishary',
          'minshawi',
          'hussary',
        ],
      );

      await settings.save();
      final loaded = await PrayerReminderSettings.load();

      expect(loaded.enabledPrayers, settings.enabledPrayers);
      expect(loaded.volumePercent, 42);
      expect(loaded.defaultMuadhdhinId, 'abdulbasit');
      expect(loaded.muadhdhinIdsByPrayer, settings.muadhdhinIdsByPrayer);
      expect(loaded.anyEnabled, isTrue);

      // Reloading a second time must not treat the newly selected voice as the
      // old pre-migration default.
      final reloaded = await PrayerReminderSettings.load();
      expect(reloaded.defaultMuadhdhinId, 'abdulbasit');
      expect(reloaded.muadhdhinIdsByPrayer, settings.muadhdhinIdsByPrayer);
    },
  );

  test('migrates legacy attached/abdulbasit keys once', () async {
    SharedPreferences.setMockInitialValues({
      'prayer_reminders': true,
      'prayer_adhan_voice': 'abdulbasit',
      'prayer_adhan_voice_for_0': 'abdulbasit',
      'prayer_adhan_voice_for_1': 'attached',
      'prayer_adhan_voice_for_2': 'nasser',
      'prayer_adhan_voice_for_3': 'abdulbasit',
      'prayer_adhan_voice_for_4': 'mishary',
      'prayer_adhan_volume_percent': 60,
    });

    final migrated = await PrayerReminderSettings.load();

    expect(migrated.defaultMuadhdhinId, 'naqshabandi');
    expect(migrated.muadhdhinIdsByPrayer, [
      'naqshabandi',
      'naqshabandi',
      'nasser',
      'naqshabandi',
      'mishary',
    ]);
    expect(migrated.enabledPrayers, [true, true, true, true, true]);
    expect(migrated.volumePercent, 60);

    // The user now deliberately picks Abdulbasit after migration.
    final choice = migrated.copyWith(
      defaultMuadhdhinId: 'abdulbasit',
      muadhdhinIdsByPrayer: List<String>.filled(5, 'abdulbasit'),
    );
    await choice.save();

    final afterChoice = await PrayerReminderSettings.load();
    expect(afterChoice.defaultMuadhdhinId, 'abdulbasit');
    expect(
      afterChoice.muadhdhinIdsByPrayer,
      List<String>.filled(5, 'abdulbasit'),
    );
  });

  test('clamps stored volume to a valid percentage', () async {
    SharedPreferences.setMockInitialValues({
      'prayer_adhan_volume_percent': 250,
    });
    final high = await PrayerReminderSettings.load();
    expect(high.volumePercent, 100);

    SharedPreferences.setMockInitialValues({
      'prayer_adhan_volume_percent': -20,
    });
    final low = await PrayerReminderSettings.load();
    expect(low.volumePercent, 0);
  });

  test('validates list lengths and volume range', () {
    expect(
      () => PrayerReminderSettings(
        enabledPrayers: const [true],
        volumePercent: 10,
        defaultMuadhdhinId: 'naqshabandi',
        muadhdhinIdsByPrayer: const ['naqshabandi'],
      ),
      throwsArgumentError,
    );
    expect(
      () => PrayerReminderSettings(
        enabledPrayers: List<bool>.filled(5, false),
        volumePercent: 101,
        defaultMuadhdhinId: 'naqshabandi',
        muadhdhinIdsByPrayer: List<String>.filled(5, 'naqshabandi'),
      ),
      throwsRangeError,
    );
  });
}
