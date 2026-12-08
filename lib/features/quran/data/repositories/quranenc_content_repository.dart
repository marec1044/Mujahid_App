import 'dart:convert';

import 'package:http/http.dart' as http;

class QuranEncEdition {
  const QuranEncEdition({
    required this.key,
    required this.title,
    required this.version,
    required this.language,
    this.author = '',
  });

  final String key;
  final String title;
  final String version;
  final String language;
  final String author;

  factory QuranEncEdition.fromJson(
    Map<String, dynamic> json, {
    required String language,
  }) {
    final key = json['key'] as String;
    final title = key == 'arabic_saadi'
        ? 'تيسير الكريم الرحمن في تفسير كلام المنان — تفسير السعدي'
        : (json['title'] ?? json['name'] ?? '') as String;
    return QuranEncEdition(
      key: key,
      title: title,
      version: (json['version'] ?? '') as String,
      language: language,
      author: (json['author'] ?? json['translator'] ?? '') as String,
    );
  }
}

class QuranEncPassage {
  const QuranEncPassage({
    required this.text,
    required this.surah,
    required this.fromVerse,
    required this.toVerse,
    required this.edition,
    this.footnotes = '',
  });

  final String text;
  final int surah;
  final int fromVerse;
  final int toVerse;
  final QuranEncEdition edition;
  final String footnotes;

  String get verseRange =>
      '$surah:$fromVerse${toVerse == fromVerse ? '' : '-$toVerse'}';
}

/// Client for QuranEnc's documented, attribution-friendly API.
/// No text is synthesized or silently substituted when the network fails.
class QuranEncContentRepository {
  QuranEncContentRepository({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;
  static final Uri _base = Uri.https('quranenc.com', '/api/v1');

  Future<List<QuranEncEdition>> translations(String language) async {
    final json = await _get('translations/list/$language');
    final list = json['translations'];
    if (list is! List) {
      throw const FormatException('Invalid QuranEnc translation catalog');
    }
    return list
        .whereType<Map<String, dynamic>>()
        .map((item) => QuranEncEdition.fromJson(item, language: language))
        .toList(growable: false);
  }

  Future<List<QuranEncEdition>> tafsirs(String language) async {
    final json = await _get('tafsirs/list/$language');
    final list = json['tafsirs'];
    if (list is! List) {
      throw const FormatException('Invalid QuranEnc tafsir catalog');
    }
    return list
        .whereType<Map<String, dynamic>>()
        .map((item) => QuranEncEdition.fromJson(item, language: language))
        .toList(growable: false);
  }

  Future<QuranEncPassage> translation({
    required QuranEncEdition edition,
    required int surah,
    required int verse,
  }) async {
    _validateLocation(surah, verse);
    final json = await _get('translation/aya/${edition.key}/$surah/$verse');
    final data = json['result'];
    if (data is! Map<String, dynamic> ||
        int.tryParse('${data['sura']}') != surah ||
        int.tryParse('${data['aya']}') != verse ||
        data['translation'] is! String) {
      throw const FormatException('QuranEnc translation reference mismatch');
    }
    return QuranEncPassage(
      text: data['translation'] as String,
      surah: surah,
      fromVerse: verse,
      toVerse: verse,
      edition: edition,
      footnotes: (data['footnotes'] ?? '') as String,
    );
  }

  Future<List<QuranEncPassage>> tafsir({
    required QuranEncEdition edition,
    required int surah,
    required int verse,
  }) async {
    _validateLocation(surah, verse);
    final json = await _get('tafsir/aya/${edition.key}/$surah/$verse');
    final list = json['result'];
    if (list is! List) {
      throw const FormatException('Invalid QuranEnc tafsir response');
    }
    final passages = <QuranEncPassage>[];
    for (final item in list.whereType<Map<String, dynamic>>()) {
      final itemSurah = item['sura'];
      final from = item['from_aya'];
      final to = item['to_aya'];
      final text = item['text'];
      if (itemSurah is int &&
          from is int &&
          to is int &&
          text is String &&
          itemSurah == surah &&
          from <= verse &&
          verse <= to) {
        passages.add(
          QuranEncPassage(
            text: text,
            surah: surah,
            fromVerse: from,
            toVerse: to,
            edition: edition,
          ),
        );
      }
    }
    if (passages.isEmpty) {
      throw const FormatException('No tafsir passage for requested verse');
    }
    return passages;
  }

  Future<Map<String, dynamic>> _get(String path) async {
    final uri = _base.replace(path: '${_base.path}/$path');
    final response = await _client
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw Exception('QuranEnc request failed (${response.statusCode})');
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid QuranEnc JSON');
    }
    return decoded;
  }

  static void _validateLocation(int surah, int verse) {
    if (surah < 1 || surah > 114 || verse < 1 || verse > 286) {
      throw ArgumentError('Invalid Quran verse reference');
    }
  }

  void close() => _client.close();
}
