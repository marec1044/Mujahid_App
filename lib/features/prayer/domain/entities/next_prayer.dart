const prayerNames = <String>['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'];
const prayerTimeIndices = <int>[0, 2, 3, 4, 5];

class NextPrayer {
  const NextPrayer({
    required this.index,
    required this.name,
    required this.time,
  });

  final int index;
  final String name;
  final DateTime time;

  static NextPrayer? find({
    required List<DateTime> todayTimes,
    required List<DateTime> tomorrowTimes,
    required DateTime now,
  }) {
    if (todayTimes.length < 6 || tomorrowTimes.isEmpty) return null;
    for (var prayer = 0; prayer < prayerTimeIndices.length; prayer++) {
      final time = todayTimes[prayerTimeIndices[prayer]];
      if (time.isAfter(now)) {
        return NextPrayer(index: prayer, name: prayerNames[prayer], time: time);
      }
    }
    return NextPrayer(index: 0, name: prayerNames[0], time: tomorrowTimes[0]);
  }
}
