import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:xml/xml.dart';

class QuranSurah {
  const QuranSurah({
    required this.number,
    required this.name,
    required this.start,
    required this.verseCount,
    required this.revelationType,
    required this.verses,
    this.englishName,
    this.transliteratedName,
    this.revelationOrder,
    this.rukus,
  });
  final int number;
  final String name;
  final int start;
  final int verseCount;
  final String revelationType;
  final List<QuranVerse> verses;
  final String? englishName;
  final String? transliteratedName;
  final int? revelationOrder;
  final int? rukus;
}

class QuranVerse {
  const QuranVerse({
    required this.surah,
    required this.number,
    required this.text,
    this.bismillah,
  });
  final int surah;
  final int number;
  final String text;
  final String? bismillah;
}

class QuranLocation {
  const QuranLocation({
    required this.surah,
    required this.verse,
    required this.page,
    required this.juz,
    required this.hizb,
    required this.quarter,
  });
  final int surah;
  final int verse;
  final int page;
  final int juz;
  final int hizb;
  final int quarter;
}

/// Reads the verbatim Tanzil Uthmani text and its official structure metadata.
class QuranCatalog {
  static QuranCatalog? _defaultCatalog;

  QuranCatalog._({
    required this.surahs,
    required this.pages,
    required this.juzs,
    required this.hizbs,
    required this.quarters,
    required this.hasStructuredMetadata,
  }) : verses = List.unmodifiable(surahs.expand((surah) => surah.verses));

  final List<QuranSurah> surahs;
  final List<QuranVerse> verses;
  final List<QuranAnchor> pages;
  final List<QuranAnchor> juzs;
  final List<QuranAnchor> hizbs;
  final List<QuranAnchor> quarters;

  /// False when the official text is available but Tanzil structure metadata is not.
  final bool hasStructuredMetadata;

  static Future<QuranCatalog> load({
    AssetBundle? bundle,
    String textAsset = 'assets/quran/quran-uthmani.xml',
    String metadataAsset = 'assets/quran/quran-data.xml',
  }) {
    if (bundle == null &&
        textAsset == 'assets/quran/quran-uthmani.xml' &&
        metadataAsset == 'assets/quran/quran-data.xml') {
      final loaded = _defaultCatalog;
      if (loaded != null) return Future.value(loaded);
      return _loadFromBundle(
        rootBundle,
        textAsset: textAsset,
        metadataAsset: metadataAsset,
      ).then((catalog) {
        _defaultCatalog = catalog;
        return catalog;
      });
    }
    return _loadFromBundle(
      bundle ?? rootBundle,
      textAsset: textAsset,
      metadataAsset: metadataAsset,
    );
  }

  static Future<QuranCatalog> _loadFromBundle(
    AssetBundle source, {
    required String textAsset,
    required String metadataAsset,
  }) async {
    final text = await source.loadString(textAsset);
    try {
      return parse(text, await source.loadString(metadataAsset));
    } on FlutterError catch (error) {
      if (!error.toString().contains('Unable to load asset')) rethrow;
      return parseTextOnly(text);
    }
  }

  static QuranCatalog parse(String textXml, String metadataXml) {
    final textDoc = XmlDocument.parse(textXml);
    final metadataDoc = XmlDocument.parse(metadataXml);
    final textSurahs = _elements(
      textDoc,
      'SURA',
    ).where((node) => _elements(node, 'AYA').isNotEmpty).toList();
    final metadataSurahs = _elements(metadataDoc, 'SURA').toList();
    if (textSurahs.length != 114 || metadataSurahs.length != 114) {
      throw FormatException('Tanzil sources must contain 114 surahs.');
    }

    final surahs = <QuranSurah>[];
    var totalVerses = 0;
    for (var i = 0; i < 114; i++) {
      final textNode = textSurahs[i];
      final metaNode = metadataSurahs[i];
      final number = _intAttribute(metaNode, 'index');
      if (number != i + 1 || _intAttribute(textNode, 'index') != number) {
        throw FormatException('Surah order is invalid at item ${i + 1}.');
      }
      final verses = _elements(textNode, 'AYA')
          .map(
            (node) => QuranVerse(
              surah: number,
              number: _intAttribute(node, 'index'),
              text: _requiredAttribute(node, 'text'),
              bismillah: _attribute(node, 'bismillah'),
            ),
          )
          .toList(growable: false);
      for (var j = 0; j < verses.length; j++) {
        if (verses[j].number != j + 1 || verses[j].text.isEmpty) {
          throw FormatException('Verse sequence is invalid in surah $number.');
        }
      }
      final expected = _intAttribute(metaNode, 'ayas');
      if (verses.length != expected) {
        throw FormatException('Verse count mismatch in surah $number.');
      }
      surahs.add(
        QuranSurah(
          number: number,
          name: _requiredAttribute(metaNode, 'name'),
          start: _optionalIntAttribute(metaNode, 'start') ?? totalVerses,
          verseCount: verses.length,
          revelationType: _requiredAttribute(metaNode, 'type'),
          englishName: _attribute(metaNode, 'ename'),
          transliteratedName: _attribute(metaNode, 'tname'),
          revelationOrder: _optionalIntAttribute(metaNode, 'order'),
          rukus: _optionalIntAttribute(metaNode, 'rukus'),
          verses: List.unmodifiable(verses),
        ),
      );
      totalVerses += verses.length;
    }
    if (totalVerses != 6236) {
      throw FormatException('Expected 6236 verses; found $totalVerses.');
    }

    final pages = _readAnchors(metadataDoc, 'PAGE', 604);
    final juzs = _readAnchors(metadataDoc, 'JUZ', 30);
    final quarters = _readAnchors(metadataDoc, 'QUARTER', 240);
    for (final anchor in [...pages, ...juzs, ...quarters]) {
      final surahNumber = anchor.key ~/ 10000;
      final verseNumber = anchor.key % 10000;
      if (surahNumber < 1 ||
          surahNumber > surahs.length ||
          verseNumber < 1 ||
          verseNumber > surahs[surahNumber - 1].verseCount) {
        throw FormatException(
          'Structure anchor points outside the Quran text.',
        );
      }
    }

    return QuranCatalog._(
      surahs: List.unmodifiable(surahs),
      pages: pages,
      juzs: juzs,
      hizbs: _hizbAnchors(quarters),
      quarters: quarters,
      hasStructuredMetadata: true,
    );
  }

  /// Parses only Tanzil's verbatim text when its separate metadata asset is absent.
  /// No page, juz, hizb, or quarter locations are inferred in this mode.
  static QuranCatalog parseTextOnly(String textXml) {
    final textDoc = XmlDocument.parse(textXml);
    final textSurahs = _elements(
      textDoc,
      'SURA',
    ).where((node) => _elements(node, 'AYA').isNotEmpty).toList();
    if (textSurahs.length != 114) {
      throw FormatException('Tanzil text must contain 114 surahs.');
    }

    final surahs = <QuranSurah>[];
    var totalVerses = 0;
    for (var i = 0; i < textSurahs.length; i++) {
      final node = textSurahs[i];
      final number = _intAttribute(node, 'index');
      if (number != i + 1) {
        throw FormatException('Surah order is invalid at item ${i + 1}.');
      }
      final verses = _elements(node, 'AYA')
          .map(
            (aya) => QuranVerse(
              surah: number,
              number: _intAttribute(aya, 'index'),
              text: _requiredAttribute(aya, 'text'),
              bismillah: _attribute(aya, 'bismillah'),
            ),
          )
          .toList(growable: false);
      for (var j = 0; j < verses.length; j++) {
        if (verses[j].number != j + 1 || verses[j].text.trim().isEmpty) {
          throw FormatException('Verse sequence is invalid in surah $number.');
        }
      }
      surahs.add(
        QuranSurah(
          number: number,
          name: _requiredAttribute(node, 'name'),
          start: totalVerses,
          verseCount: verses.length,
          revelationType: '',
          verses: List.unmodifiable(verses),
        ),
      );
      totalVerses += verses.length;
    }
    if (totalVerses != 6236) {
      throw FormatException('Expected 6236 verses; found $totalVerses.');
    }
    return QuranCatalog._(
      surahs: List.unmodifiable(surahs),
      pages: const [],
      juzs: const [],
      hizbs: const [],
      quarters: const [],
      hasStructuredMetadata: false,
    );
  }

  List<QuranVerse> versesForPage(int page) {
    if (page < 1 || page > pages.length) return const [];
    final start = pages[page - 1].key;
    final end = page < pages.length ? pages[page].key : 99999999;
    return verses
        .where((verse) {
          final key = _key(verse.surah, verse.number);
          return key >= start && key < end;
        })
        .toList(growable: false);
  }

  QuranLocation? locationForPage(int page) =>
      page < 1 || page > pages.length ? null : _location(pages[page - 1].key);
  QuranLocation? locationForJuz(int juz) =>
      juz < 1 || juz > juzs.length ? null : _location(juzs[juz - 1].key);
  QuranLocation? locationForHizb(int hizb) =>
      hizb < 1 || hizb > hizbs.length ? null : _location(hizbs[hizb - 1].key);
  QuranLocation? locationForQuarter(int quarter) =>
      quarter < 1 || quarter > quarters.length
      ? null
      : _location(quarters[quarter - 1].key);
  QuranLocation? locationForSurah(int surah) =>
      !hasStructuredMetadata || surah < 1 || surah > 114
      ? null
      : _location(_key(surah, 1));
  QuranSurah? surah(int number) =>
      number < 1 || number > 114 ? null : surahs[number - 1];

  QuranLocation? locationForVerse(int surah, int verse) {
    if (!hasStructuredMetadata ||
        surah < 1 ||
        surah > 114 ||
        verse < 1 ||
        verse > surahs[surah - 1].verseCount) {
      return null;
    }
    return _location(_key(surah, verse));
  }

  List<QuranVerse> versesForSurah(int surah) =>
      surah < 1 || surah > surahs.length ? const [] : surahs[surah - 1].verses;

  List<QuranVerse> search(String query, {bool ignoreDiacritics = true}) {
    final needle = _normalize(query, ignoreDiacritics);
    if (needle.isEmpty) return const [];
    return verses
        .where(
          (verse) =>
              _normalize(verse.text, ignoreDiacritics).contains(needle) ||
              (verse.bismillah != null &&
                  _normalize(
                    verse.bismillah!,
                    ignoreDiacritics,
                  ).contains(needle)),
        )
        .toList(growable: false);
  }

  QuranLocation? _location(int key) {
    final verse = verses.lastWhere(
      (item) => _key(item.surah, item.number) <= key,
      orElse: () => verses.first,
    );
    return QuranLocation(
      surah: verse.surah,
      verse: verse.number,
      page: _partitionAt(pages, key),
      juz: _partitionAt(juzs, key),
      hizb: _partitionAt(hizbs, key),
      quarter: _partitionAt(quarters, key),
    );
  }

  int _partitionAt(List<QuranAnchor> anchors, int key) {
    var value = anchors.first.index;
    for (final anchor in anchors) {
      if (anchor.key > key) break;
      value = anchor.index;
    }
    return value;
  }

  static List<XmlElement> _elements(XmlNode parent, String tag) => parent
      .descendants
      .whereType<XmlElement>()
      .where((node) => node.name.local.toUpperCase() == tag)
      .toList(growable: false);

  static List<QuranAnchor> _hizbAnchors(List<QuranAnchor> quarters) =>
      List.unmodifiable(
        quarters
            .where((anchor) => (anchor.index - 1) % 4 == 0)
            .map(
              (anchor) => QuranAnchor(
                index: ((anchor.index - 1) ~/ 4) + 1,
                key: anchor.key,
              ),
            ),
      );

  static List<QuranAnchor> _readAnchors(
    XmlDocument doc,
    String tag,
    int expected,
  ) {
    final anchors =
        _elements(doc, tag)
            .map(
              (node) => QuranAnchor(
                index: _intAttribute(node, 'index'),
                key: _key(
                  _intAttribute(node, 'sura'),
                  _intAttribute(node, 'aya'),
                ),
              ),
            )
            .toList()
          ..sort((a, b) => a.index.compareTo(b.index));
    if (anchors.length != expected) {
      throw FormatException(
        'Expected $expected $tag records; found ${anchors.length}.',
      );
    }
    for (var i = 0; i < anchors.length; i++) {
      if (anchors[i].index != i + 1 ||
          (i > 0 && anchors[i - 1].key >= anchors[i].key)) {
        throw FormatException('$tag records are incomplete or out of order.');
      }
    }
    return List.unmodifiable(anchors);
  }

  static String _normalize(String value, bool stripMarks) {
    final trimmed = value.trim();
    return stripMarks
        ? trimmed.replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
        : trimmed;
  }

  static int _key(int surah, int verse) => surah * 10000 + verse;

  static int _intAttribute(XmlElement node, String name) {
    final value = int.tryParse(_requiredAttribute(node, name));
    if (value == null) throw FormatException('Invalid $name attribute.');
    return value;
  }

  static int? _optionalIntAttribute(XmlElement node, String name) {
    final value = _attribute(node, name);
    return value == null ? null : int.tryParse(value);
  }

  static String _requiredAttribute(XmlElement node, String name) {
    final value = _attribute(node, name);
    if (value == null || value.isEmpty) {
      throw FormatException('Missing $name attribute in ${node.name.local}.');
    }
    return value;
  }

  static String? _attribute(XmlElement node, String name) {
    for (final attribute in node.attributes) {
      if (attribute.name.local.toLowerCase() == name.toLowerCase()) {
        return attribute.value;
      }
    }
    return null;
  }
}

class QuranAnchor {
  const QuranAnchor({required this.index, required this.key});
  final int index;
  final int key;
}
