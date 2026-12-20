class QuranReciter {
  const QuranReciter({required this.name, required this.path});

  final String name;
  final String path;

  Uri audioForSurah(int surah) {
    if (surah < 1 || surah > 114) throw ArgumentError.value(surah, 'surah');
    return Uri.https(
      'cdn.mp3quran.net',
      '/audio/$path/${surah.toString().padLeft(3, '0')}.mp3',
    );
  }

  static const verified = <QuranReciter>[
    QuranReciter(name: 'عبد الرحمن السديس', path: 'abdulrahman-sudais/r1'),
    QuranReciter(
      name: 'عبد الباسط عبد الصمد – مرتل',
      path: 'abdulbasit-abdulsamad/r3',
    ),
    QuranReciter(name: 'مشاري العفاسي', path: 'mishary-alafasy/r1'),
    QuranReciter(name: 'محمود خليل الحصري', path: 'mahmoud-husary/r1'),
    QuranReciter(name: 'ماهر المعيقلي', path: 'maher-muaiqly/r1'),
    QuranReciter(name: 'ياسر الدوسري', path: 'yasser-dosari/r1'),
  ];
}
