import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mujahid/features/quran/data/repositories/quranenc_content_repository.dart';

void main() {
  group('QuranEncContentRepository', () {
    test('loads attributed translation editions from API catalog', () async {
      final repository = QuranEncContentRepository(
        client: MockClient((request) async {
          expect(request.url.path, '/api/v1/translations/list/en');
          return http.Response(
            jsonEncode({
              'translations': [
                {
                  'key': 'english_saheeh',
                  'title': 'English Translation - Noor International',
                  'version': '1.1.2',
                },
              ],
            }),
            200,
          );
        }),
      );
      final editions = await repository.translations('en');
      expect(editions, hasLength(1));
      expect(editions.single.key, 'english_saheeh');
      expect(editions.single.version, '1.1.2');
      repository.close();
    });

    test(
      'rejects a translation whose verse reference does not match',
      () async {
        final repository = QuranEncContentRepository(
          client: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'result': {'sura': '2', 'aya': '1', 'translation': 'wrong ref'},
              }),
              200,
            ),
          ),
        );
        const edition = QuranEncEdition(
          key: 'example',
          title: 'Edition',
          version: '1',
          language: 'en',
        );
        await expectLater(
          repository.translation(edition: edition, surah: 1, verse: 1),
          throwsFormatException,
        );
        repository.close();
      },
    );

    test('selects tafsir blocks that cover the requested verse only', () async {
      final repository = QuranEncContentRepository(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'result': [
                {
                  'sura': 1,
                  'from_aya': 1,
                  'to_aya': 7,
                  'text': 'verified passage',
                  'type': 'tafsir',
                },
                {
                  'sura': 2,
                  'from_aya': 1,
                  'to_aya': 5,
                  'text': 'different surah',
                },
              ],
            }),
            200,
          ),
        ),
      );
      const edition = QuranEncEdition(
        key: 'arabic_saadi',
        title: 'Tafsir as-Saadi',
        version: '1.0.0',
        language: 'ar',
      );
      final result = await repository.tafsir(
        edition: edition,
        surah: 1,
        verse: 6,
      );
      expect(result, hasLength(1));
      expect(result.single.verseRange, '1:1-7');
      expect(result.single.text, 'verified passage');
      repository.close();
    });

    test(
      'rejects malformed HTTP response without inventing fallback text',
      () async {
        final repository = QuranEncContentRepository(
          client: MockClient((_) async => http.Response('unavailable', 503)),
        );
        const edition = QuranEncEdition(
          key: 'x',
          title: 'x',
          version: 'x',
          language: 'en',
        );
        await expectLater(
          repository.translation(edition: edition, surah: 1, verse: 1),
          throwsException,
        );
        repository.close();
      },
    );
  });
}
