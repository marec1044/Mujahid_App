import '../../domain/entities/adhkar_category.dart';
import '../../domain/entities/dhikr.dart';

/// Sourced remembrance content for the four daily adhkar categories.
abstract final class AdhkarCatalog {
  static const categories = <AdhkarCategory>[
    AdhkarCategory(
      id: 'morning',
      title: 'أذكار الصباح',
      subtitle: 'ابدأ يومك بذكر الله',
      detail: '٣ أذكار مختارة • نحو ٥ دقائق',
      sessionTitle: 'صباحٌ عامر بالذكر',
      wirdLabel: 'ورد الصباح',
      completionNote: 'حُفظ اكتمال وردك لهذا الصباح.',
      dhikrs: [
        Dhikr(
          id: 'morning-istighfar',
          title: 'سيد الاستغفار',
          text:
              'اللَّهُمَّ أَنْتَ رَبِّي لَا إِلَهَ إِلَّا أَنْتَ، خَلَقْتَنِي وَأَنَا عَبْدُكَ، '
              'وَأَنَا عَلَى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، أَعُوذُ بِكَ مِنْ شَرِّ مَا صَنَعْتُ، '
              'أَبُوءُ لَكَ بِنِعْمَتِكَ عَلَيَّ، وَأَبُوءُ لَكَ بِذَنْبِي، فَاغْفِرْ لِي، '
              'فَإِنَّهُ لَا يَغْفِرُ الذُّنُوبَ إِلَّا أَنْتَ.',
          source: 'صحيح البخاري • ٦٣٠٦',
          targetCount: 1,
          estimatedMinutes: 1,
        ),
        Dhikr(
          id: 'morning-rida',
          title: 'الرضا بالله',
          text:
              'رَضِيتُ بِاللَّهِ رَبًّا، وَبِالْإِسْلَامِ دِينًا، وَبِمُحَمَّدٍ '
              'صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ نَبِيًّا.',
          source: 'سنن أبي داود • ٥٠٧٣',
          targetCount: 3,
          estimatedMinutes: 1,
        ),
        Dhikr(
          id: 'morning-tasbih',
          title: 'سبحان الله وبحمده',
          text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ.',
          source: 'صحيح مسلم • ٢٦٩١',
          targetCount: 10,
          estimatedMinutes: 3,
        ),
      ],
    ),
    AdhkarCategory(
      id: 'evening',
      title: 'أذكار المساء',
      subtitle: 'سكينة في ختام يومك',
      detail: 'ورد المساء',
      sessionTitle: 'مساءٌ تسكنه السكينة',
      wirdLabel: 'ورد المساء',
      completionNote: 'حُفظ اكتمال وردك لهذا المساء.',
      dhikrs: [
        Dhikr(
          id: 'evening-ayat-kursi',
          title: 'آية الكرسي',
          text:
              'اللَّهُ لَا إِلَهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ، لَا تَأْخُذُهُ سِنَةٌ وَلَا نَوْمٌ، '
              'لَهُ مَا فِي السَّمَاوَاتِ وَمَا فِي الْأَرْضِ، مَنْ ذَا الَّذِي يَشْفَعُ عِنْدَهُ '
              'إِلَّا بِإِذْنِهِ، يَعْلَمُ مَا بَيْنَ أَيْدِيهِمْ وَمَا خَلْفَهُمْ، وَلَا يُحِيطُونَ '
              'بِشَيْءٍ مِنْ عِلْمِهِ إِلَّا بِمَا شَاءَ، وَسِعَ كُرْسِيُّهُ السَّمَاوَاتِ وَالْأَرْضَ، '
              'وَلَا يَئُودُهُ حِفْظُهُمَا، وَهُوَ الْعَلِيُّ الْعَظِيمُ.',
          source: 'سورة البقرة • الآية ٢٥٥',
          targetCount: 1,
          estimatedMinutes: 2,
        ),
        Dhikr(
          id: 'evening-kalimat',
          title: 'كلمات الله التامات',
          text:
              'أَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّاتِ مِنْ شَرِّ مَا خَلَقَ.',
          source: 'صحيح مسلم • ٢٧٠٩',
          targetCount: 3,
          estimatedMinutes: 1,
        ),
        Dhikr(
          id: 'evening-bismillah',
          title: 'بسم الله الذي لا يضر',
          text:
              'بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ، '
              'وَهُوَ السَّمِيعُ الْعَلِيمُ.',
          source: 'سنن أبي داود • ٥٠٨٨',
          targetCount: 3,
          estimatedMinutes: 1,
        ),
        Dhikr(
          id: 'evening-tasbih',
          title: 'سبحان الله وبحمده',
          text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ.',
          source: 'صحيح مسلم • ٢٦٩١',
          targetCount: 10,
          estimatedMinutes: 3,
        ),
      ],
    ),
    AdhkarCategory(
      id: 'after_prayer',
      title: 'أذكار بعد الصلاة',
      subtitle: 'ذكرٌ يرافق صلاتك',
      detail: 'بعد كل صلاة مكتوبة',
      sessionTitle: 'ذكرٌ يرافق صلاتك',
      wirdLabel: 'ورد ما بعد الصلاة',
      completionNote: 'حُفظ اكتمال وردك بعد الصلاة.',
      dhikrs: [
        Dhikr(
          id: 'prayer-istighfar',
          title: 'الاستغفار',
          text: 'أَسْتَغْفِرُ اللَّهَ.',
          source: 'صحيح مسلم • ٥٩١',
          targetCount: 3,
          estimatedMinutes: 1,
        ),
        Dhikr(
          id: 'prayer-salam',
          title: 'اللهم أنت السلام',
          text:
              'اللَّهُمَّ أَنْتَ السَّلَامُ وَمِنْكَ السَّلَامُ، تَبَارَكْتَ يَا ذَا الْجَلَالِ وَالْإِكْرَامِ.',
          source: 'صحيح مسلم • ٥٩١',
          targetCount: 1,
          estimatedMinutes: 1,
        ),
        Dhikr(
          id: 'prayer-tasbih',
          title: 'التسبيح',
          text: 'سُبْحَانَ اللَّهِ.',
          source: 'صحيح مسلم • ٥٩٧',
          targetCount: 33,
          estimatedMinutes: 2,
        ),
        Dhikr(
          id: 'prayer-tahmid',
          title: 'التحميد',
          text: 'الْحَمْدُ لِلَّهِ.',
          source: 'صحيح مسلم • ٥٩٧',
          targetCount: 33,
          estimatedMinutes: 2,
        ),
        Dhikr(
          id: 'prayer-takbir',
          title: 'التكبير',
          text: 'اللَّهُ أَكْبَرُ.',
          source: 'صحيح مسلم • ٥٩٧',
          targetCount: 33,
          estimatedMinutes: 2,
        ),
        Dhikr(
          id: 'prayer-tahlil',
          title: 'لا إله إلا الله وحده',
          text:
              'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ، '
              'وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ.',
          source: 'صحيح مسلم • ٥٩٧',
          targetCount: 1,
          estimatedMinutes: 1,
        ),
      ],
    ),
    AdhkarCategory(
      id: 'sleep',
      title: 'أذكار النوم',
      subtitle: 'اختم يومك بالطمأنينة',
      detail: 'قبل النوم',
      sessionTitle: 'نومٌ على طمأنينة',
      wirdLabel: 'ورد النوم',
      completionNote: 'حُفظ اكتمال وردك لهذه الليلة.',
      dhikrs: [
        Dhikr(
          id: 'sleep-ayat-kursi',
          title: 'آية الكرسي',
          text:
              'اللَّهُ لَا إِلَهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ، لَا تَأْخُذُهُ سِنَةٌ وَلَا نَوْمٌ، '
              'لَهُ مَا فِي السَّمَاوَاتِ وَمَا فِي الْأَرْضِ، مَنْ ذَا الَّذِي يَشْفَعُ عِنْدَهُ '
              'إِلَّا بِإِذْنِهِ، يَعْلَمُ مَا بَيْنَ أَيْدِيهِمْ وَمَا خَلْفَهُمْ، وَلَا يُحِيطُونَ '
              'بِشَيْءٍ مِنْ عِلْمِهِ إِلَّا بِمَا شَاءَ، وَسِعَ كُرْسِيُّهُ السَّمَاوَاتِ وَالْأَرْضَ، '
              'وَلَا يَئُودُهُ حِفْظُهُمَا، وَهُوَ الْعَلِيُّ الْعَظِيمُ.',
          source: 'سورة البقرة • الآية ٢٥٥',
          targetCount: 1,
          estimatedMinutes: 2,
        ),
        Dhikr(
          id: 'sleep-name',
          title: 'باسمك اللهم أموت وأحيا',
          text: 'بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا.',
          source: 'صحيح البخاري • ٦٣٢٤',
          targetCount: 1,
          estimatedMinutes: 1,
        ),
        Dhikr(
          id: 'sleep-protection',
          title: 'اللهم قني عذابك',
          text: 'اللَّهُمَّ قِنِي عَذَابَكَ يَوْمَ تَبْعَثُ عِبَادَكَ.',
          source: 'سنن أبي داود • ٥٠٤٥',
          targetCount: 3,
          estimatedMinutes: 1,
        ),
        Dhikr(
          id: 'sleep-tasbih',
          title: 'سبحان الله وبحمده',
          text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ.',
          source: 'صحيح مسلم • ٢٦٩١',
          targetCount: 10,
          estimatedMinutes: 3,
        ),
      ],
    ),
  ];

  static AdhkarCategory? byId(String id) {
    for (final category in categories) {
      if (category.id == id) return category;
    }
    return null;
  }
}
