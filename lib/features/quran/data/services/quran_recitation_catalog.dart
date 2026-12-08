class QuranReciter {
  const QuranReciter({required this.name, required this.path});

  final String name;
  final String path;

  Uri audioForSurah(int surah) {
    if (surah < 1 || surah > 114) throw ArgumentError.value(surah, 'surah');
    return Uri.https(
      'download.quranicaudio.com',
      '/quran/$path/${surah.toString().padLeft(3, '0')}.mp3',
    );
  }

  static const verified = <QuranReciter>[
    QuranReciter(name: 'عبد الرحمن السديس', path: 'abdurrahmaan_as-sudays'),
    QuranReciter(
      name: 'عبد الباسط عبد الصمد – مرتل',
      path: 'abdul_basit_murattal',
    ),
    QuranReciter(name: 'مشاري العفاسي', path: 'mishaari_raashid_al_3afaasee'),
    QuranReciter(
      name: 'محمود خليل الحصري',
      path: 'mahmood_khaleel_al-husaree_iza3a',
    ),
    QuranReciter(name: 'ماهر المعيقلي', path: 'maher_almu3aiqly/year1440'),
    QuranReciter(name: 'ياسر الدوسري', path: 'yasser_ad-dussary'),
  ];
}
