import 'package:adhan/adhan.dart' as adhan;

import '../../domain/entities/prayer_quiet_window.dart';

/// Builds local prayer windows so routine reminders are delayed away from
/// prayer times. Uses the same city and calculation method as the home page
/// until the app stores a user-selected prayer location.
class PrayerQuietWindowsProvider {
  const PrayerQuietWindowsProvider({
    this.days = 7,
    this.prayerQuietDuration = const Duration(minutes: 20),
  });

  final int days;
  final Duration prayerQuietDuration;

  static final _alexandria = adhan.Coordinates(31.2001, 29.9187);

  List<PrayerQuietWindow> call({DateTime? now}) {
    final reference = now ?? DateTime.now();
    final parameters = adhan.CalculationMethod.egyptian.getParameters()
      ..madhab = adhan.Madhab.shafi;
    final windows = <PrayerQuietWindow>[];
    for (var day = 0; day < days; day++) {
      final date = DateTime(
        reference.year,
        reference.month,
        reference.day + day,
      );
      final times = adhan.PrayerTimes(
        _alexandria,
        adhan.DateComponents.from(date),
        parameters,
      );
      for (final prayer in [
        times.fajr,
        times.dhuhr,
        times.asr,
        times.maghrib,
        times.isha,
      ]) {
        windows.add(
          PrayerQuietWindow(
            start: prayer,
            end: prayer.add(prayerQuietDuration),
          ),
        );
      }
    }
    return windows;
  }
}
