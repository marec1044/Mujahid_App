import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/quran/data/services/quran_recitation_catalog.dart';

void main() {
  test('verified reciter catalog builds current direct surah MP3 URLs', () {
    expect(QuranReciter.verified, hasLength(6));
    final surah = QuranReciter.verified.first.audioForSurah(1);
    expect(surah.host, 'cdn.mp3quran.net');
    expect(surah.path, '/audio/abdulrahman-sudais/r1/001.mp3');
    expect(
      QuranReciter.verified.last.audioForSurah(114).path,
      '/audio/yasser-dosari/r1/114.mp3',
    );
  });

  test('rejects invalid surah number before forming an audio URL', () {
    expect(
      () => QuranReciter.verified.first.audioForSurah(115),
      throwsArgumentError,
    );
  });
}
