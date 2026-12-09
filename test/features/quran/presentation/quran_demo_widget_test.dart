import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/quran/domain/entities/quran_ayah.dart';
import 'package:mujahid/features/quran/domain/entities/quran_surah.dart';
import 'package:mujahid/features/quran/domain/repositories/quran_repository.dart';
import 'package:mujahid/features/quran/presentation/widgets/quran_demo_widget.dart';

class _FakeQuranRepository implements QuranRepository {
  _FakeQuranRepository({this.ayahs, this.error});

  final List<QuranAyah>? ayahs;
  final Object? error;

  @override
  Future<List<QuranSurah>> getSurahs() async => <QuranSurah>[];

  @override
  Future<QuranSurah?> getSurah(int number) async => null;

  @override
  Future<List<QuranAyah>> getAyahs(int surahNumber, {int? limit}) async {
    if (error != null) throw error!;
    var result = ayahs ?? const <QuranAyah>[];
    if (limit != null) {
      result = result.take(limit).toList();
    }
    return result;
  }
}

void main() {
  testWidgets('renders ayahs returned by the repository', (tester) async {
    final repository = _FakeQuranRepository(
      ayahs: [
        const QuranAyah(
          surahNumber: 1,
          number: 1,
          text: 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
        ),
        const QuranAyah(
          surahNumber: 1,
          number: 2,
          text: 'ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ',
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: QuranDemoWidget(repository: repository)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ'), findsOneWidget);
    expect(find.text('ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ'), findsOneWidget);
  });

  testWidgets('shows the empty state when no ayahs are available', (
    tester,
  ) async {
    final repository = _FakeQuranRepository(ayahs: []);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: QuranDemoWidget(repository: repository)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('لا توجد آيات مسحوبة'), findsOneWidget);
  });

  testWidgets('shows the error state when the repository fails', (
    tester,
  ) async {
    final repository = _FakeQuranRepository(error: Exception('offline'));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: QuranDemoWidget(repository: repository)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('تعذّر تحميل آيات القرآن'), findsOneWidget);
  });
}
