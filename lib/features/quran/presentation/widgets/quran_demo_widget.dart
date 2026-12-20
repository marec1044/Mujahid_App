import 'package:flutter/material.dart';

import '../../../../app/theme/mujahid_fonts.dart';
import '../../domain/entities/quran_ayah.dart';
import '../../domain/repositories/quran_repository.dart';

/// Minimal technical demonstration of the offline Quran content.
///
/// Reads the ayahs of Al-Fatihah through [QuranRepository] — backed by the
/// Drift database loaded by the bundled [QuranLoader] — instead of touching the
/// raw JSON asset. The real reading interface will replace this later.
class QuranDemoWidget extends StatelessWidget {
  const QuranDemoWidget({super.key, required this.repository});

  final QuranRepository repository;

  /// Al-Fatihah (1), shown in full (7 ayahs).
  static const int _surahNumber = 1;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<QuranAyah>>(
      future: repository.getAyahs(_surahNumber),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final ayahs = snapshot.data;
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'تعذّر تحميل آيات القرآن',
                textDirection: TextDirection.rtl,
              ),
            ),
          );
        }
        if (ayahs == null || ayahs.isEmpty) {
          return const Center(child: Text('لا توجد آيات مسحوبة'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: ayahs.length,
          itemBuilder: (context, index) {
            final ayah = ayahs[index];
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                ayah.text,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.center,
                style: MujahidFonts.applyHafs(
                  Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            );
          },
        );
      },
    );
  }
}
