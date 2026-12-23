import 'package:mujahid/shared/navigation/app_back_navigation.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/mujahid_fonts.dart';
import '../../../../app/theme/theme_controller.dart';
import '../../../../shared/utils/arabic_text_formatters.dart';
import '../../data/repositories/tanzil_quran_repository.dart';
import '../../data/repositories/quranenc_content_repository.dart';
import '../../data/services/quran_daily_reminder_service.dart';
import '../../data/services/quran_recitation_catalog.dart';
import '../../data/services/quran_recitation_matcher.dart';
import '../../../intelligent_reminders/domain/use_cases/record_routine_completion.dart';
import '../state/quran_wird_store.dart';
import '../state/quran_progress_store.dart';
import '../../quran_attribution.dart';
import '../../../../shared/widgets/hafs_text.dart';
import '../../../../shared/widgets/mujahid_bottom_navigation_bar.dart';

const _surahNames = <String>[
  'الفاتحة',
  'البقرة',
  'آل عمران',
  'النساء',
  'المائدة',
  'الأنعام',
  'الأعراف',
  'الأنفال',
  'التوبة',
  'يونس',
  'هود',
  'يوسف',
  'الرعد',
  'إبراهيم',
  'الحجر',
  'النحل',
  'الإسراء',
  'الكهف',
  'مريم',
  'طه',
  'الأنبياء',
  'الحج',
  'المؤمنون',
  'النور',
  'الفرقان',
  'الشعراء',
  'النمل',
  'القصص',
  'العنكبوت',
  'الروم',
  'لقمان',
  'السجدة',
  'الأحزاب',
  'سبأ',
  'فاطر',
  'يس',
  'الصافات',
  'ص',
  'الزمر',
  'غافر',
  'فصلت',
  'الشورى',
  'الزخرف',
  'الدخان',
  'الجاثية',
  'الأحقاف',
  'محمد',
  'الفتح',
  'الحجرات',
  'ق',
  'الذاريات',
  'الطور',
  'النجم',
  'القمر',
  'الرحمن',
  'الواقعة',
  'الحديد',
  'المجادلة',
  'الحشر',
  'الممتحنة',
  'الصف',
  'الجمعة',
  'المنافقون',
  'التغابن',
  'الطلاق',
  'التحريم',
  'الملك',
  'القلم',
  'الحاقة',
  'المعارج',
  'نوح',
  'الجن',
  'المزمل',
  'المدثر',
  'القيامة',
  'الإنسان',
  'المرسلات',
  'النبأ',
  'النازعات',
  'عبس',
  'التكوير',
  'الانفطار',
  'المطففين',
  'الانشقاق',
  'البروج',
  'الطارق',
  'الأعلى',
  'الغاشية',
  'الفجر',
  'البلد',
  'الشمس',
  'الليل',
  'الضحى',
  'الشرح',
  'التين',
  'العلق',
  'القدر',
  'البينة',
  'الزلزلة',
  'العاديات',
  'القارعة',
  'التكاثر',
  'العصر',
  'الهمزة',
  'الفيل',
  'قريش',
  'الماعون',
  'الكوثر',
  'الكافرون',
  'النصر',
  'المسد',
  'الإخلاص',
  'الفلق',
  'الناس',
];

class QuranPage extends StatefulWidget {
  const QuranPage({super.key, this.contentRepository, this.routineRecorder});

  final QuranEncContentRepository? contentRepository;

  /// Injectable for widget tests; production records through the local DB.
  final RecordRoutineCompletion? routineRecorder;

  @override
  State<QuranPage> createState() => _QuranPageState();
}

class _QuranPageState extends State<QuranPage> {
  static const _homeSection = 0;
  static const _readerSection = 1;
  static const _surahSection = 2;
  static const _recitationSection = 3;
  static const _recitersSection = 4;
  static const _tafsirSection = 5;
  static const _translationSection = 6;
  static const _searchSection = 7;
  static const _memorizationSection = 8;
  static const _bookmarksSection = 9;
  static const _toolsSection = 10;
  static const _pageKey = QuranProgressStore.pageKey;
  static const _surahKey = QuranProgressStore.surahKey;
  static const _fontKey = 'quran.reader.fontSize';
  static const _comfortKey = 'quran.reader.comfort';
  static const _displayPagesKey = 'quran.reader.displayPages';
  static const _bookmarksKey = 'quran.reader.bookmarks';
  static const _bookmarkNamesKey = 'quran.reader.bookmarkNames';
  static const _favoritesKey = 'quran.reader.favorites';
  static const _notesKey = 'quran.reader.notes';
  static const _memorizedVersesKey = 'quran.reader.memorizedVerses';
  static const _reviewVersesKey = 'quran.reader.reviewVerses';
  static const _hideMemorizedKey = 'quran.reader.hideMemorized';
  static const _hideAllVerseTextKey = 'quran.reader.hideAllVerseText';
  static const _dailyHifzTargetKey = 'quran.reader.dailyHifzTarget';
  static const _khatmaDaysKey = 'quran.reader.khatmaDays';
  static const _khatmaStartKey = 'quran.reader.khatmaStartDay';
  static const _dailyReminderEnabledKey = 'quran.reader.dailyReminderEnabled';
  static const _dailyReminderHourKey = 'quran.reader.dailyReminderHour';
  static const _dailyReminderMinuteKey = 'quran.reader.dailyReminderMinute';
  static const _tafsirEditionKey = 'quran.reader.tafsirEdition';
  static const _translationEditionKeys = 'quran.reader.translationEditions';
  static const _audioReciterKey = 'quran.reader.audioReciter';
  static const _audioRateKey = 'quran.reader.audioRate';
  static const _audioRepeatSurahKey = 'quran.reader.audioRepeatSurah';
  static const _supportedAudioRates = <double>[0.5, 0.75, 1, 1.25, 1.5, 1.75];
  static const _recitationMethodChannel = MethodChannel(
    'mujahid/quran_recitation',
  );
  static const _recitationEventChannel = EventChannel(
    'mujahid/quran_recitation_events',
  );

  int _page = 1;
  int _surah = 1;
  int _juz = 1;
  int _hizb = 1;
  int _quarter = 1;
  double _fontSize = 22;
  bool _comfort = false;
  bool _displayPages = true;
  bool _loading = true;
  bool _catalogLoading = true;
  // Open directly into the Mushaf when the Quran feature is entered. The
  // dashboard remains one tap away in the section strip.
  int _section = _readerSection;
  List<String> _bookmarks = [];
  Map<String, String> _bookmarkNames = {};
  Set<String> _favorites = {};
  Set<String> _memorizedVerses = {};
  Set<String> _reviewVerses = {};
  bool _hideMemorizedVerses = false;
  bool _hideAllVerseText = false;
  int _dailyHifzTarget = 5;
  Map<String, String> _verseNotes = {};
  QuranCatalog? _catalog;
  bool _ignoreDiacritics = true;
  int _khatmaDays = 30;
  String _khatmaStartDay = '';
  Set<String> _completedWirdDays = {};
  List<QuranVerse> _searchResults = [];
  String _searchQuery = '';
  String _surahFilter = '';
  String? _selectedVerseKey;
  final ScrollController _surahScrollController = ScrollController();
  final PageController _mushafPageController = PageController();
  Timer? _locationSaveTimer;
  final Map<String, GlobalKey> _verseKeys = {};
  final Map<String, TapGestureRecognizer> _verseTapRecognizers = {};
  late final QuranEncContentRepository _quranEnc =
      widget.contentRepository ?? QuranEncContentRepository();
  final QuranDailyReminderService _dailyReminder = QuranDailyReminderService();
  late final _routineRecorder =
      widget.routineRecorder ?? RecordRoutineCompletion();
  AudioPlayer? _audioPlayer;
  int _reciterIndex = 0;
  bool _audioPlaying = false;
  bool _audioLoading = false;
  bool _audioListenersSet = false;
  bool _audioHasSource = false;
  bool _audioRepeatSurah = false;
  bool _audioControlsExpanded = false;
  Future<void> _audioChangeFuture = Future<void>.value();
  double _audioRate = 1;
  int _audioSurah = 1;
  Duration _audioPosition = Duration.zero;
  Duration _audioDuration = Duration.zero;
  String? _tafsirEdition;
  String? _studyVerseKey;
  Map<String, String> _translationEditions = {};
  bool _dailyReminderEnabled = false;
  int _dailyReminderHour = 9;
  int _dailyReminderMinute = 0;
  bool _contentLoadingDialogOpen = false;
  StreamSubscription<dynamic>? _recitationEventsSubscription;
  QuranVerse? _recitationVerse;
  QuranRecitationMatch? _recitationMatch;
  String _recitationPartial = '';
  String _recitationFinal = '';
  String? _recitationError;
  bool _recitationListening = false;
  double _recitationLevel = 0;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  @override
  void dispose() {
    _surahScrollController.dispose();
    _mushafPageController.dispose();
    _locationSaveTimer?.cancel();
    if (!_loading) unawaited(_saveLocation());
    for (final recognizer in _verseTapRecognizers.values) {
      recognizer.dispose();
    }
    _audioPlayer?.dispose();
    unawaited(_recitationEventsSubscription?.cancel());
    if (_recitationListening &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android) {
      unawaited(
        _recitationMethodChannel
            .invokeMethod<void>('stop')
            .catchError((Object _) {}),
      );
    }
    _quranEnc.close();
    super.dispose();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final startDay = prefs.getString(_khatmaStartKey) ?? _todayKey;
    if (!prefs.containsKey(_khatmaStartKey)) {
      await prefs.setString(_khatmaStartKey, startDay);
    }
    if (!mounted) return;
    setState(() {
      _page = (prefs.getInt(_pageKey) ?? 1).clamp(1, 604).toInt();
      _surah = (prefs.getInt(_surahKey) ?? 1).clamp(1, 114).toInt();
      _audioSurah = _surah;
      _reciterIndex = (prefs.getInt(_audioReciterKey) ?? 0)
          .clamp(0, QuranReciter.verified.length - 1)
          .toInt();
      final savedRate = prefs.getDouble(_audioRateKey) ?? 1;
      _audioRate = _supportedAudioRates.contains(savedRate) ? savedRate : 1;
      _audioRepeatSurah = prefs.getBool(_audioRepeatSurahKey) ?? false;
      _fontSize = (prefs.getDouble(_fontKey) ?? 22).clamp(18, 36).toDouble();
      _comfort = prefs.getBool(_comfortKey) ?? false;
      _displayPages = prefs.getBool(_displayPagesKey) ?? true;
      _bookmarks = prefs.getStringList(_bookmarksKey) ?? [];
      final rawBookmarkNames = prefs.getString(_bookmarkNamesKey);
      if (rawBookmarkNames != null) {
        try {
          _bookmarkNames = Map<String, String>.from(
            jsonDecode(rawBookmarkNames) as Map,
          );
        } catch (_) {
          _bookmarkNames = {};
        }
      }
      _favorites = (prefs.getStringList(_favoritesKey) ?? []).toSet();
      _memorizedVerses = (prefs.getStringList(_memorizedVersesKey) ?? [])
          .toSet();
      _reviewVerses = (prefs.getStringList(_reviewVersesKey) ?? []).toSet();
      _hideMemorizedVerses = prefs.getBool(_hideMemorizedKey) ?? false;
      _hideAllVerseText = prefs.getBool(_hideAllVerseTextKey) ?? false;
      _dailyHifzTarget =
          [3, 5, 10, 20].contains(prefs.getInt(_dailyHifzTargetKey))
          ? prefs.getInt(_dailyHifzTargetKey)!
          : 5;
      _dailyReminderEnabled = prefs.getBool(_dailyReminderEnabledKey) ?? false;
      _dailyReminderHour = prefs.getInt(_dailyReminderHourKey) ?? 9;
      _dailyReminderMinute = prefs.getInt(_dailyReminderMinuteKey) ?? 0;
      _tafsirEdition = prefs.getString(_tafsirEditionKey);
      try {
        _translationEditions = Map<String, String>.from(
          jsonDecode(prefs.getString(_translationEditionKeys) ?? '{}') as Map,
        );
      } catch (_) {
        _translationEditions = {};
      }
      _khatmaDays = [7, 15, 30].contains(prefs.getInt(_khatmaDaysKey))
          ? prefs.getInt(_khatmaDaysKey)!
          : 30;
      _khatmaStartDay = startDay;
      _completedWirdDays =
          (prefs.getStringList(QuranWirdStore.storageKey) ?? []).toSet();
      final rawNotes = prefs.getString(_notesKey);
      if (rawNotes != null) {
        try {
          _verseNotes = Map<String, String>.from(jsonDecode(rawNotes) as Map);
        } catch (_) {
          _verseNotes = {};
        }
      }
      _loading = false;
    });
    unawaited(_loadCatalog());
  }

  Future<void> _loadCatalog() async {
    QuranCatalog? catalog;
    try {
      catalog = await QuranCatalog.load();
    } catch (error) {
      debugPrint('Unable to load Quran source: $error');
      catalog = null;
    }
    if (!mounted) return;
    setState(() {
      _catalog = catalog;
      _catalogLoading = false;
      if (catalog != null && catalog.hasStructuredMetadata) {
        _page = _page.clamp(1, catalog.pages.length).toInt();
        final location = catalog.locationForPage(_page);
        if (location != null) {
          _surah = location.surah;
          _audioSurah = location.surah;
          _juz = location.juz;
          _hizb = location.hizb;
          _quarter = location.quarter;
        }
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_mushafPageController.hasClients) return;
      _mushafPageController.jumpToPage(_page - 1);
    });
  }

  String _surahName(int number) =>
      _catalog?.surah(number)?.name ?? _surahNames[number - 1];
  Future<void> _saveLocation() async {
    await QuranProgressStore.save(
      surah: _surah,
      page: _catalog?.hasStructuredMetadata == true ? _page : null,
    );
  }

  Future<void> _setPage(int value, {bool fromSwipe = false}) async {
    if (_catalog?.hasStructuredMetadata != true) return;
    final target = value.clamp(1, _catalog?.pages.length ?? 604).toInt();
    if (target == _page) return;
    final location = _catalog?.locationForPage(target);
    if (location != null) unawaited(_changeAudioSurah(location.surah));
    setState(() {
      _page = target;
      _selectedVerseKey = null;
      _studyVerseKey = null;
      if (location != null) {
        _surah = location.surah;
        _audioSurah = location.surah;
        _juz = location.juz;
        _hizb = location.hizb;
        _quarter = location.quarter;
      }
    });
    if (!fromSwipe) _animateReaderToPage(target);
    _scheduleLocationSave();
  }

  Future<void> _changeAudioSurah(int surah) {
    final target = surah.clamp(1, 114).toInt();
    if (target == _audioSurah) return _audioChangeFuture;
    _audioHasSource = false;
    if (mounted) {
      setState(() {
        _audioSurah = target;
        _audioPlaying = false;
        _audioLoading = false;
        _audioPosition = Duration.zero;
        _audioDuration = Duration.zero;
      });
    } else {
      _audioSurah = target;
    }
    final previousChange = _audioChangeFuture;
    final player = _audioPlayer;
    _audioChangeFuture = previousChange.then((_) async {
      try {
        await player?.stop();
      } catch (_) {
        // The selected surah still changes if an old source failed to stop.
      }
    });
    return _audioChangeFuture;
  }

  void _animateReaderToPage(int page) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_mushafPageController.hasClients) return;
      final currentPage = _mushafPageController.page?.round();
      if (currentPage == page - 1) return;
      _mushafPageController.animateToPage(
        page - 1,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _scheduleLocationSave() {
    _locationSaveTimer?.cancel();
    _locationSaveTimer = Timer(const Duration(milliseconds: 350), () {
      unawaited(_saveLocation());
    });
  }

  Future<void> _setSurah(int index) async {
    final target = index.clamp(1, 114).toInt();
    unawaited(_changeAudioSurah(target));
    final location = _catalog?.locationForSurah(target);
    if (_surah != target) _verseKeys.clear();
    setState(() {
      _surah = target;
      _audioSurah = target;
      _section = _readerSection;
      _selectedVerseKey = null;
      _studyVerseKey = null;
      if (location != null) {
        _page = location.page;
        _juz = location.juz;
        _hizb = location.hizb;
        _quarter = location.quarter;
      }
    });
    _animateReaderToPage(_page);
    await _saveLocation();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_surahScrollController.hasClients) {
        _surahScrollController.jumpTo(0);
      }
    });
  }

  Future<void> _navigateTo(String kind, int value) async {
    final catalog = _catalog;
    final location = switch (kind) {
      'juz' => catalog?.locationForJuz(value),
      'hizb' => catalog?.locationForHizb(value),
      'quarter' => catalog?.locationForQuarter(value),
      _ => null,
    };
    if (location == null) {
      setState(() {
        if (kind == 'juz') _juz = value;
        if (kind == 'hizb') _hizb = value;
        if (kind == 'quarter') _quarter = value;
      });
      return;
    }
    unawaited(_changeAudioSurah(location.surah));
    setState(() {
      _page = location.page;
      _surah = location.surah;
      _audioSurah = location.surah;
      _juz = location.juz;
      _hizb = location.hizb;
      _quarter = location.quarter;
      _selectedVerseKey = null;
      _studyVerseKey = null;
    });
    _animateReaderToPage(_page);
    await _saveLocation();
  }

  Future<void> _addBookmark() async {
    final key = _catalog?.hasStructuredMetadata == true
        ? 'page:$_page'
        : 'surah:$_surah';
    setState(() {
      if (!_bookmarks.contains(key)) _bookmarks = [..._bookmarks, key];
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_bookmarksKey, _bookmarks);
    if (mounted) _message('حُفظ موضع القراءة في العلامات المرجعية');
  }

  Future<void> _removeBookmark(String item) async {
    setState(() => _bookmarks.remove(item));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_bookmarksKey, _bookmarks);
  }

  String _bookmarkLabel(String value) {
    final savedName = _bookmarkNames[value]?.trim();
    if (savedName != null && savedName.isNotEmpty) {
      return '$savedName • ${_defaultBookmarkLabel(value)}';
    }
    return _defaultBookmarkLabel(value);
  }

  String _defaultBookmarkLabel(String value) {
    final parts = value.split(':');
    if (parts.length == 3 && parts[0] == 'verse') {
      final surah = int.tryParse(parts[1]) ?? 1;
      final verse = int.tryParse(parts[2]) ?? 1;
      return '${_surahName(surah)} • الآية ${_toArabic(verse)}';
    }
    if (parts.length == 2 && parts[0] == 'page') {
      return 'ص ${_toArabic(int.tryParse(parts[1]) ?? 1)} • صفحة ${_toArabic(int.tryParse(parts[1]) ?? 1)}';
    }
    if (parts.length == 2 && parts[0] == 'surah') {
      final number = int.tryParse(parts[1]) ?? 1;
      return 'سورة ${_surahName(number)}';
    }
    return value;
  }

  Future<void> _renameBookmark(String key) async {
    var name = _bookmarkNames[key] ?? '';
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تسمية العلامة المرجعية'),
        content: TextField(
          autofocus: true,
          onChanged: (value) => name = value,
          decoration: InputDecoration(
            hintText: 'مثال: موضع ورد اليوم',
            labelText: _defaultBookmarkLabel(key),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, name.trim()),
            child: const Text('حفظ الاسم'),
          ),
        ],
      ),
    );
    if (result == null) return;
    setState(() {
      if (result.isEmpty) {
        _bookmarkNames.remove(key);
      } else {
        _bookmarkNames[key] = result;
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_bookmarkNamesKey, jsonEncode(_bookmarkNames));
  }

  Future<void> _restoreBookmark(String value) async {
    final parts = value.split(':');
    if (parts.length == 2 && parts[0] == 'page') {
      await _setPage(int.tryParse(parts[1]) ?? 1);
    } else if (parts.length == 2 && parts[0] == 'surah') {
      await _setSurah(int.tryParse(parts[1]) ?? 1);
    } else if (parts.length == 3 && parts[0] == 'verse') {
      final surah = int.tryParse(parts[1]);
      final verseNumber = int.tryParse(parts[2]);
      final verse = surah == null || verseNumber == null
          ? null
          : _catalog
                ?.surah(surah)
                ?.verses
                .where((item) => item.number == verseNumber)
                .firstOrNull;
      if (verse != null) await _goToVerse(verse);
    }
    if (mounted) setState(() => _section = _readerSection);
  }

  Future<void> _changeFont(double amount) async {
    setState(() => _fontSize = (_fontSize + amount).clamp(20, 40).toDouble());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_fontKey, _fontSize);
  }

  Future<void> _toggleComfort() async {
    setState(() => _comfort = !_comfort);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_comfortKey, _comfort);
  }

  Future<void> _setDisplayPages(bool value) async {
    if (_displayPages == value) return;
    setState(() => _displayPages = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_displayPagesKey, value);
    if (value) _animateReaderToPage(_page);
  }

  String _toArabic(int value) {
    const digits = '٠١٢٣٤٥٦٧٨٩';
    return value.toString().split('').map((d) => digits[int.parse(d)]).join();
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value), behavior: SnackBarBehavior.floating),
    );
  }

  QuranVerse? _currentRecitationVerse() {
    final catalog = _catalog;
    if (catalog == null) return null;

    final key = _selectedVerseKey ?? _studyVerseKey;
    if (key != null) {
      final parts = key.split(':');
      if (parts.length == 2) {
        final surahNumber = int.tryParse(parts[0]);
        final verseNumber = int.tryParse(parts[1]);
        if (surahNumber != null && verseNumber != null) {
          final selected = catalog
              .surah(surahNumber)
              ?.verses
              .where((verse) => verse.number == verseNumber)
              .firstOrNull;
          if (selected != null) return selected;
        }
      }
    }

    final visibleVerses = _displayPages
        ? catalog.versesForPage(_page)
        : catalog.versesForSurah(_surah);
    return visibleVerses.firstOrNull;
  }

  Future<void> _toggleLiveRecitation() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      _message('التعرّف الصوتي متاح حاليًا على Android فقط.');
      return;
    }
    if (_recitationListening) {
      try {
        await _recitationMethodChannel.invokeMethod<void>('stop');
      } on PlatformException catch (error) {
        if (mounted) _message('تعذر إيقاف التعرف الصوتي: ${error.message}');
      }
      if (mounted) setState(() => _recitationListening = false);
      return;
    }

    final target = _currentRecitationVerse();
    if (target == null) {
      _message('افتح المصحف واختر الآية التي تريد تسميعها.');
      return;
    }

    setState(() {
      _recitationVerse = target;
      _selectedVerseKey = _verseKey(target);
      _studyVerseKey = _verseKey(target);
      _recitationMatch = null;
      _recitationPartial = '';
      _recitationFinal = '';
      _recitationError = null;
      _recitationLevel = 0;
    });

    _recitationEventsSubscription ??= _recitationEventChannel
        .receiveBroadcastStream()
        .listen(
          _handleRecitationEvent,
          onError: (Object error) {
            if (!mounted) return;
            setState(() {
              _recitationListening = false;
              _recitationError = 'تعذر الاتصال بخدمة التعرف الصوتي.';
            });
          },
        );

    try {
      final available = await _recitationMethodChannel.invokeMethod<bool>(
        'isAvailable',
      );
      if (available != true) {
        if (mounted) {
          setState(() {
            _recitationError = 'لا توجد خدمة تعرّف على الكلام على هذا الجهاز.';
          });
        }
        return;
      }
      final started = await _recitationMethodChannel
          .invokeMethod<bool>('start', {
            'locale': 'ar-EG',
            'biasingStrings': target.text
                .split(RegExp(r'\s+'))
                .where((word) => word.isNotEmpty)
                .toList(),
          });
      if (!mounted) return;
      setState(() => _recitationListening = started == true);
      if (started != true) {
        setState(() => _recitationError = 'لم يتم منح إذن الميكروفون.');
      }
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _recitationListening = false;
        _recitationError = error.message ?? 'تعذر بدء التعرف الصوتي.';
      });
    } on MissingPluginException {
      if (!mounted) return;
      setState(() {
        _recitationListening = false;
        _recitationError =
            'تعذّر تشغيل الميكروفون. تحقّق من الإذن وحاول مجددًا.';
      });
    }
  }

  (String, QuranRecitationMatch?) _bestRecitationHypothesis(
    String verse,
    Iterable<String> hypotheses,
  ) {
    String? bestText;
    QuranRecitationMatch? bestMatch;
    var bestScore = double.infinity;
    var bestLength = -1;
    for (final hypothesis in hypotheses) {
      final text = hypothesis.trim();
      if (text.isEmpty) continue;
      final match = QuranRecitationMatcher.compare(verse, text);
      if (match == null) continue;
      final recognizedWordCount = text.split(RegExp(r'\s+')).length;
      final denominator = math.max(match.matchedLength, recognizedWordCount);
      final score = match.distance / math.max(1, denominator);
      if (score < bestScore ||
          (score == bestScore && match.matchedLength > bestLength)) {
        bestText = text;
        bestMatch = match;
        bestScore = score;
        bestLength = match.matchedLength;
      }
    }
    return (bestText ?? '', bestMatch);
  }

  void _handleRecitationEvent(dynamic event) {
    if (!mounted || event is! Map) return;
    final data = Map<String, dynamic>.from(event);
    final type = data['type'] as String?;
    switch (type) {
      case 'listening':
      case 'speechStarted':
        setState(() {
          _recitationListening = true;
          _recitationError = null;
        });
        break;
      case 'retrying':
        setState(() {
          _recitationListening = true;
          _recitationError = data['message'] as String?;
        });
        break;
      case 'level':
        final level = (data['value'] as num?)?.toDouble() ?? 0;
        setState(
          () => _recitationLevel = ((level + 2) / 14).clamp(0, 1).toDouble(),
        );
        break;
      case 'partial':
        final alternatives =
            (data['alternatives'] as List<dynamic>? ?? const [])
                .whereType<String>();
        final partial = data['text'] as String? ?? '';
        final target = _recitationVerse;
        final hypothesis = target == null
            ? (partial, null)
            : _bestRecitationHypothesis(target.text, [
                partial,
                ...alternatives,
              ]);
        setState(() => _recitationPartial = hypothesis.$1);
        break;
      case 'final':
        final recognized = (data['text'] as String? ?? '').trim();
        final alternatives =
            (data['alternatives'] as List<dynamic>? ?? const [])
                .whereType<String>();
        final target = _recitationVerse;
        final hypothesis = target == null
            ? (recognized, null)
            : _bestRecitationHypothesis(target.text, [
                recognized,
                ...alternatives,
              ]);
        if (hypothesis.$1.isEmpty) return;
        setState(() {
          _recitationFinal = hypothesis.$1;
          _recitationPartial = '';
          _recitationMatch = hypothesis.$2;
        });
        break;
      case 'stopped':
        setState(() => _recitationListening = false);
        break;
      case 'error':
        setState(() {
          _recitationListening = false;
          _recitationError =
              data['message'] as String? ?? 'خطأ في التعرف الصوتي.';
        });
        break;
      default:
        break;
    }
  }

  Widget _recitationFeedback(ColorScheme colors) {
    final target = _recitationVerse;
    if (target == null &&
        !_recitationListening &&
        _recitationError == null &&
        _recitationFinal.isEmpty) {
      return const SizedBox.shrink();
    }

    final match = _recitationMatch;
    final targetWords =
        match?.targetWords ?? target?.text.split(RegExp(r'\s+')) ?? [];
    final shownVerse = match == null
        ? targetWords
        : targetWords.sublist(
            match.startIndex,
            match.startIndex + match.matchedLength,
          );
    return Container(
      width: double.infinity,
      margin: const EdgeInsetsDirectional.fromSTEB(10, 6, 10, 3),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: .62),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                _recitationListening ? Icons.mic_rounded : Icons.graphic_eq,
                color: AppColors.primary,
                size: 19,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  target == null
                      ? 'تسميع الآية'
                      : 'التسميع: ${_surahName(target.surah)} ${_toArabic(target.number)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              if (_recitationListening)
                SizedBox(
                  width: 42,
                  child: LinearProgressIndicator(
                    value: _recitationLevel == 0 ? null : _recitationLevel,
                    minHeight: 3,
                    color: AppColors.primary,
                  ),
                ),
            ],
          ),
          if (_recitationError != null) ...[
            const SizedBox(height: 4),
            Text(
              _recitationError!,
              style: TextStyle(color: colors.error, fontSize: 12),
            ),
          ],
          if (_recitationPartial.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'ما أسمعه: $_recitationPartial',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
            ),
          ],
          if (_recitationFinal.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'النص الذي تعرّف عليه الجهاز: $_recitationFinal',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
            if (match != null) ...[
              const SizedBox(height: 3),
              Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: 'راجعي الكلمات المظللة: '),
                    for (var index = 0; index < shownVerse.length; index++)
                      TextSpan(
                        text: '${shownVerse[index]} ',
                        style: TextStyle(
                          color:
                              match.mismatchedWordIndexes.contains(
                                match.startIndex + index,
                              )
                              ? colors.error
                              : colors.onSurface,
                          fontWeight:
                              match.mismatchedWordIndexes.contains(
                                match.startIndex + index,
                              )
                              ? FontWeight.w800
                              : FontWeight.normal,
                        ),
                      ),
                  ],
                ),
                textDirection: TextDirection.rtl,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 12,
                ),
              ),
              Text(
                match.exact
                    ? 'المقطع المسموع يطابق النص وفق التعرف الآلي.'
                    : match.extraRecognizedWords > 0
                    ? 'تعرّف الجهاز على كلمات زائدة خارج موضع المقطع؛ قد يكون ذلك خطأً من التعرف الصوتي.'
                    : 'ظهر اختلاف محتمل في المقطع؛ قد يخطئ التعرف الصوتي، فراجعي الآية بنفسك.',
                style: TextStyle(fontSize: 11, color: colors.onSurfaceVariant),
              ),
            ],
          ],
          const SizedBox(height: 3),
          Text(
            'خصوصيتك محفوظة: لا يحتفظ التطبيق بصوتك. قد تختلف دقة التعرّف بحسب وضوح التلاوة والجهاز، فراجع النص بنفسك.',
            style: TextStyle(
              fontSize: 10,
              height: 1.35,
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final paper = _comfort
        ? const Color(0xFFF6F0DF)
        : Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF172D2C)
        : const Color(0xFFFFFEFA);
    return PopScope<Object?>(
      canPop: GoRouter.maybeOf(context)?.canPop() ?? Navigator.canPop(context),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(AppRoutes.home);
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        bottomNavigationBar: _section == _readerSection
            ? _readerBottomBar(colors)
            : MujahidBottomNavigationBar(
                currentDestination: MujahidDestination.quran,
                onDestinationSelected: (destination) {
                  if (destination == MujahidDestination.quran) return;
                  appNavigate(context, switch (destination) {
                    MujahidDestination.home => AppRoutes.home,
                    MujahidDestination.settings => '/settings',
                    MujahidDestination.prayer => AppRoutes.prayer,
                    MujahidDestination.prayerCompanions => '/fajr-companions',
                    MujahidDestination.ai => '/ai-assistant',
                    MujahidDestination.quran => '/quran',
                  });
                },
              ),
        body: SafeArea(
          bottom: false,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : Directionality(
                  textDirection: TextDirection.rtl,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 760;
                      final compact =
                          constraints.maxWidth < 600 ||
                          constraints.maxHeight < 650;
                      return Column(
                        children: [
                          if (_section == _readerSection)
                            _readerTopBar(colors, compact: compact)
                          else ...[
                            _header(colors, compact: compact),
                            if (_section != _homeSection) ...[
                              if (_section != _searchSection)
                                _locationBar(colors, compact: compact),
                              _sectionTabs(colors, compact: compact),
                            ],
                          ],
                          Expanded(
                            child: Center(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: wide ? 900 : 680,
                                ),
                                child: _sectionBody(paper, colors),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
        ),
      ),
    );
  }

  Widget _readerTopBar(ColorScheme colors, {required bool compact}) => Padding(
    padding: EdgeInsets.fromLTRB(8, compact ? 4 : 8, 8, compact ? 2 : 6),
    child: Row(
      children: [
        // Keep the reading controls compact so the Mushaf takes most of the
        // screen, as in the reference.
        IconButton(
          tooltip: 'قائمة أقسام القرآن',
          onPressed: _openQuranMenu,
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints.tightFor(width: 44, height: 46),
          padding: EdgeInsets.zero,
          icon: const Icon(Icons.menu_rounded),
        ),
        Expanded(
          child: Container(
            constraints: const BoxConstraints(minHeight: 54),
            padding: const EdgeInsetsDirectional.fromSTEB(10, 5, 5, 5),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest.withValues(alpha: .75),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        onTap: _chooseSurah,
                        child: Text(
                          'سُورَةُ ${_surahName(_surah)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      if (_catalog?.hasStructuredMetadata == true)
                        Row(
                          children: [
                            _tinyLocation(
                              MediaQuery.sizeOf(context).width < 430
                                  ? 'ص'
                                  : 'صفحة',
                              _page,
                              604,
                              (value) => _setPage(value),
                            ),
                            _locationDivider(colors),
                            _tinyLocation(
                              MediaQuery.sizeOf(context).width < 430
                                  ? 'ج'
                                  : 'جزء',
                              _juz,
                              30,
                              (value) => _navigateTo('juz', value),
                            ),
                            _locationDivider(colors),
                            _tinyLocation(
                              MediaQuery.sizeOf(context).width < 430
                                  ? 'ح'
                                  : 'حزب',
                              _hizb,
                              60,
                              (value) => _navigateTo('hizb', value),
                            ),
                          ],
                        )
                      else
                        Text(
                          _catalogLoading
                              ? 'جارٍ تجهيز المصحف…'
                              : 'اختر السورة للقراءة',
                          style: TextStyle(
                            fontSize: 10,
                            color: colors.onSurface.withValues(alpha: .58),
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'حفظ موضع القراءة',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 38,
                    height: 38,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: _addBookmark,
                  icon: const Icon(Icons.bookmark_add_outlined),
                ),
              ],
            ),
          ),
        ),
        IconButton(
          tooltip: 'البحث في القرآن',
          onPressed: () => setState(() => _section = _searchSection),
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints.tightFor(width: 44, height: 46),
          padding: EdgeInsets.zero,
          icon: const Icon(Icons.search_rounded),
        ),
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Theme.of(context).colorScheme.onSurface,
              width: 1.2,
            ),
          ),
          child: IconButton(
            tooltip: 'إعدادات المصحف والتلاوة',
            onPressed: _openReaderSettings,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 46, height: 46),
            icon: Icon(
              Icons.settings_rounded,
              size: 25,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _tinyLocation(
    String label,
    int value,
    int max,
    ValueChanged<int> onChange,
  ) => InkWell(
    onTap: () => _chooseNumber(label, value, max, onChange),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Text(
        '$label ${_toArabic(value)}',
        style: const TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 11,
          height: 1.15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );

  Widget _locationDivider(ColorScheme colors) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 5),
    child: Container(width: 1, height: 12, color: colors.outlineVariant),
  );

  Future<void>
  _openReaderSettings() => Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute<void>(
      builder: (settingsRouteContext) => Scaffold(
        backgroundColor: Theme.of(settingsRouteContext).scaffoldBackgroundColor,
        body: Directionality(
          textDirection: TextDirection.rtl,
          child: SafeArea(
            child: StatefulBuilder(
              builder: (context, sheetSetState) => Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 8, 12, 12),
                    child: Row(
                      textDirection: TextDirection.ltr,
                      children: [
                        IconButton(
                          tooltip: 'إغلاق الإعدادات',
                          onPressed: () => Navigator.pop(settingsRouteContext),
                          icon: const Icon(Icons.close_rounded),
                        ),
                        const Expanded(
                          child: Text(
                            'إعدادات المصحف',
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
                      children: [
                        _settingsSectionTitle('مظهر القرآن'),
                        const SizedBox(height: 8),
                        _settingsGroup([
                          _settingsChoiceRow(
                            icon: Icons.auto_stories_rounded,
                            title: 'عرض المصحف',
                            child: Wrap(
                              spacing: 8,
                              children: [
                                _settingsOption(
                                  'صفحات',
                                  _displayPages,
                                  () async {
                                    await _setDisplayPages(true);
                                    if (context.mounted) sheetSetState(() {});
                                  },
                                ),
                                _settingsOption(
                                  'سورة',
                                  !_displayPages,
                                  () async {
                                    await _setDisplayPages(false);
                                    if (context.mounted) sheetSetState(() {});
                                  },
                                ),
                              ],
                            ),
                          ),
                          _settingsChoiceRow(
                            icon: Icons.text_fields_rounded,
                            title: 'حجم الخط · ${_fontSize.round()}',
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.text_decrease_rounded,
                                  size: 19,
                                ),
                                Expanded(
                                  child: Slider(
                                    min: 18,
                                    max: 36,
                                    divisions: 18,
                                    value: _fontSize.clamp(18, 36).toDouble(),
                                    onChanged: (value) {
                                      setState(() => _fontSize = value);
                                      sheetSetState(() {});
                                    },
                                    onChangeEnd: (value) async {
                                      final prefs =
                                          await SharedPreferences.getInstance();
                                      await prefs.setDouble(_fontKey, value);
                                    },
                                  ),
                                ),
                                const Icon(
                                  Icons.text_increase_rounded,
                                  size: 19,
                                ),
                              ],
                            ),
                          ),
                          _settingsToggleRow(
                            icon: Icons.wb_sunny_outlined,
                            title: 'لون قراءة مريح',
                            value: _comfort,
                            onChanged: (_) {
                              _toggleComfort();
                              sheetSetState(() {});
                            },
                          ),
                        ]),
                        const SizedBox(height: 22),
                        _settingsSectionTitle('التلاوة'),
                        const SizedBox(height: 8),
                        _settingsGroup([
                          _settingsChoiceRow(
                            icon: Icons.record_voice_over_rounded,
                            title: 'القارئ',
                            child: DropdownButton<int>(
                              isExpanded: true,
                              value: _reciterIndex,
                              underline: const SizedBox.shrink(),
                              items: [
                                for (
                                  var i = 0;
                                  i < QuranReciter.verified.length;
                                  i++
                                )
                                  DropdownMenuItem(
                                    value: i,
                                    child: Text(
                                      QuranReciter.verified[i].name,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (index) {
                                if (index != null) {
                                  _setAudioReciter(index).then((_) {
                                    if (context.mounted) sheetSetState(() {});
                                  });
                                }
                              },
                            ),
                          ),
                          _settingsChoiceRow(
                            icon: Icons.speed_rounded,
                            title: 'سرعة التلاوة',
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: _supportedAudioRates
                                  .map(
                                    (rate) => _settingsOption(
                                      '${rate}x',
                                      _audioRate == rate,
                                      () async {
                                        await _setAudioRate(rate);
                                        if (context.mounted) {
                                          sheetSetState(() {});
                                        }
                                      },
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                          _settingsToggleRow(
                            icon: Icons.repeat_rounded,
                            title: 'تكرار السورة',
                            value: _audioRepeatSurah,
                            onChanged: (value) {
                              _setAudioRepeatSurah(value);
                              sheetSetState(() {});
                            },
                          ),
                          _settingsToggleRow(
                            icon: Icons.equalizer_rounded,
                            title: 'إظهار مشغل التلاوة',
                            value: _audioControlsExpanded,
                            onChanged: (value) {
                              setState(() => _audioControlsExpanded = value);
                              sheetSetState(() {});
                            },
                          ),
                        ]),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _settingsGroup(List<Widget> children) => Container(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: Theme.of(
          context,
        ).colorScheme.outlineVariant.withValues(alpha: .55),
      ),
    ),
    child: Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          children[i],
          if (i != children.length - 1)
            Divider(
              height: 1,
              indent: 18,
              endIndent: 18,
              color: Theme.of(
                context,
              ).colorScheme.outlineVariant.withValues(alpha: .55),
            ),
        ],
      ],
    ),
  );

  Widget _settingsChoiceRow({
    required IconData icon,
    required String title,
    required Widget child,
  }) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              icon,
              size: 22,
              color: Theme.of(context).colorScheme.onSurface,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 15))),
          ],
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 34, top: 10),
          child: child,
        ),
      ],
    ),
  );

  Widget _settingsToggleRow({
    required IconData icon,
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    leading: Icon(icon, size: 22),
    title: Text(title),
    trailing: Switch.adaptive(
      value: value,
      activeTrackColor: AppColors.primary,
      onChanged: onChanged,
    ),
  );

  Widget _settingsOption(String label, bool selected, VoidCallback onTap) =>
      OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: selected
              ? Colors.white
              : Theme.of(context).colorScheme.onSurface,
          backgroundColor: selected ? Colors.black : null,
          side: BorderSide(
            color: selected
                ? Colors.black
                : Theme.of(context).colorScheme.outline,
          ),
          minimumSize: const Size(62, 40),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),
        child: Text(label),
      );

  Widget _settingsSectionTitle(String title) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Text(
      title,
      style: const TextStyle(
        color: AppColors.primary,
        fontSize: 14,
        fontWeight: FontWeight.w800,
      ),
    ),
  );

  Future<void> _setAudioReciter(int index) async {
    if (index < 0 || index >= QuranReciter.verified.length) return;
    if (_reciterIndex == index) return;
    await _audioChangeFuture;
    if (_reciterIndex != index && (_audioHasSource || _audioPlaying)) {
      try {
        await _audioPlayer?.stop();
      } catch (_) {
        // Changing the reciter must invalidate the old recording either way.
      }
    }
    if (mounted) {
      setState(() {
        _reciterIndex = index;
        _audioHasSource = false;
        _audioPlaying = false;
        _audioLoading = false;
        _audioPosition = Duration.zero;
        _audioDuration = Duration.zero;
      });
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_audioReciterKey, index);
  }

  Future<void> _setAudioRate(double rate) async {
    if (!_supportedAudioRates.contains(rate)) return;
    if (mounted) setState(() => _audioRate = rate);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_audioRateKey, rate);
    if (_audioPlayer != null && _audioHasSource) {
      try {
        await _audioPlayer!.setPlaybackRate(rate);
      } catch (_) {
        if (mounted) _message('لا تدعم المنصة الحالية تغيير سرعة الصوت.');
      }
    }
  }

  Future<void> _setAudioRepeatSurah(bool value) async {
    if (mounted) setState(() => _audioRepeatSurah = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_audioRepeatSurahKey, value);
  }

  Widget _header(ColorScheme colors, {required bool compact}) => Padding(
    padding: EdgeInsets.fromLTRB(20, compact ? 6 : 12, 20, compact ? 4 : 8),
    child: Row(
      children: [
        if (_section == _readerSection)
          IconButton(
            tooltip: 'قائمة أقسام القرآن',
            onPressed: _openQuranMenu,
            icon: const Icon(Icons.menu_rounded, color: AppColors.primary),
          )
        else
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(
              Icons.menu_book_rounded,
              color: AppColors.primary,
            ),
          ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _sectionTitle,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: colors.onSurface,
                ),
              ),
              if (!compact)
                Text(
                  'قراءة هادئة على طريقتك',
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.onSurface.withValues(alpha: .58),
                  ),
                ),
            ],
          ),
        ),
        if (_section == _readerSection) ...[
          IconButton(
            tooltip: 'البحث في القرآن',
            onPressed: () => setState(() => _section = _searchSection),
            icon: const Icon(Icons.search_rounded),
          ),
          IconButton(
            tooltip: 'حفظ موضع القراءة',
            onPressed: _addBookmark,
            icon: const Icon(Icons.bookmark_add_outlined),
          ),
        ],
        IconButton(
          tooltip: 'تصغير الخط',
          onPressed: () => _changeFont(-1),
          icon: const Icon(Icons.text_decrease_rounded),
        ),
        IconButton(
          tooltip: 'تكبير الخط',
          onPressed: () => _changeFont(1),
          icon: const Icon(Icons.text_increase_rounded),
        ),
        IconButton(
          tooltip: Theme.of(context).brightness == Brightness.dark
              ? 'تفعيل الوضع الفاتح'
              : 'تفعيل الوضع الداكن',
          onPressed: () =>
              AppThemeController.toggleFrom(Theme.of(context).brightness),
          icon: Icon(
            Theme.of(context).brightness == Brightness.dark
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined,
          ),
        ),
      ],
    ),
  );

  Widget _locationBar(ColorScheme colors, {required bool compact}) => Padding(
    padding: EdgeInsets.symmetric(horizontal: 20, vertical: compact ? 4 : 7),
    child: Container(
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: compact ? 9 : 12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: .65)),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: _chooseSurah,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!compact)
                    Text(
                      'السورة الحالية',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurface.withValues(alpha: .56),
                      ),
                    ),
                  Text(
                    _surahName(_surah),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: colors.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_catalog?.hasStructuredMetadata == true) ...[
            _locationPill('صفحة', _page, 604, (v) => _setPage(v), colors),
            const SizedBox(width: 7),
            _locationPill(
              'جزء',
              _juz,
              30,
              (v) => _navigateTo('juz', v),
              colors,
            ),
            const SizedBox(width: 7),
            _locationPill(
              'حزب',
              _hizb,
              60,
              (v) => _navigateTo('hizb', v),
              colors,
            ),
            const SizedBox(width: 7),
            _locationPill(
              'ربع',
              _quarter,
              240,
              (v) => _navigateTo('quarter', v),
              colors,
            ),
          ] else
            Flexible(
              child: Text(
                'اختر سورة للمتابعة',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10,
                  color: colors.onSurface.withValues(alpha: .58),
                ),
              ),
            ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'حفظ موضع القراءة',
            onPressed: _addBookmark,
            icon: const Icon(
              Icons.bookmark_add_outlined,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _locationPill(
    String label,
    int value,
    int max,
    ValueChanged<int> onChange,
    ColorScheme colors,
  ) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: () => _chooseNumber(label, value, max, onChange),
    child: Container(
      constraints: const BoxConstraints(minWidth: 52),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: colors.onSurface.withValues(alpha: .54),
            ),
          ),
          Text(
            _toArabic(value),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: colors.onSurface,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _sectionTabs(ColorScheme colors, {required bool compact}) {
    const labels = [
      'المصحف',
      'السور',
      'التلاوة',
      'القراء',
      'التفسير',
      'الترجمة',
      'البحث',
      'الحفظ',
      'علاماتي',
      'الختمة والورد',
    ];
    const icons = [
      Icons.auto_stories_outlined,
      Icons.list_alt_rounded,
      Icons.headphones_rounded,
      Icons.record_voice_over_rounded,
      Icons.menu_book_rounded,
      Icons.translate_rounded,
      Icons.search_rounded,
      Icons.school_outlined,
      Icons.bookmarks_outlined,
      Icons.calendar_month_rounded,
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: 20, vertical: compact ? 5 : 9),
      child: Row(
        children: List.generate(
          labels.length,
          (i) => Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: ChoiceChip(
              label: Text(labels[i]),
              avatar: Icon(icons[i], size: 17),
              selected: _section == i + 1,
              onSelected: (_) => setState(() => _section = i + 1),
              selectedColor: AppColors.primary.withValues(alpha: .13),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openQuranMenu() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'أقسام القرآن الكريم',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheetContext).height * .56,
              ),
              child: GridView.count(
                crossAxisCount: MediaQuery.sizeOf(sheetContext).width >= 600
                    ? 4
                    : 3,
                mainAxisExtent: 64,
                shrinkWrap: true,
                physics: const ClampingScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: const <(String, IconData, int)>[
                  ('المصحف', Icons.auto_stories_outlined, _readerSection),
                  ('السور', Icons.list_alt_rounded, _surahSection),
                  ('التلاوة', Icons.headphones_rounded, _recitationSection),
                  ('القراء', Icons.record_voice_over_rounded, _recitersSection),
                  ('التفسير', Icons.menu_book_rounded, _tafsirSection),
                  ('الترجمة', Icons.translate_rounded, _translationSection),
                  ('البحث', Icons.search_rounded, _searchSection),
                  ('الحفظ', Icons.school_outlined, _memorizationSection),
                  ('علاماتي', Icons.bookmarks_outlined, _bookmarksSection),
                  (
                    'الختمة والورد',
                    Icons.calendar_month_rounded,
                    _toolsSection,
                  ),
                ].map((item) => _readerMenuTile(sheetContext, item)).toList(),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _readerMenuTile(
    BuildContext sheetContext,
    (String, IconData, int) item,
  ) => Card(
    margin: EdgeInsets.zero,
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        Navigator.pop(sheetContext);
        setState(() => _section = item.$3);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(item.$2, color: AppColors.primary, size: 21),
            const SizedBox(height: 5),
            Text(
              item.$1,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _readerBottomBar(ColorScheme colors) => SafeArea(
    top: false,
    minimum: const EdgeInsets.only(bottom: 4),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_recitationListening ||
            _recitationFinal.isNotEmpty ||
            _recitationError != null)
          _recitationFeedback(colors),
        if (_audioControlsExpanded) _expandedAudioPlayer(colors),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(18, 9, 18, 8),
          child: Row(
            children: [
              _readerPlayButton(),
              const Spacer(),
              _readerActionButton(
                tooltip: _recitationListening ? 'إيقاف التسميع' : 'التسميع',
                icon: _recitationListening
                    ? Icons.mic_off_rounded
                    : Icons.mic_none_rounded,
                active: _recitationListening,
                onPressed: _toggleLiveRecitation,
              ),
              const SizedBox(width: 9),
              _readerActionButton(
                tooltip: 'حفظ موضع القراءة',
                icon: Icons.bookmark_add_outlined,
                onPressed: _addBookmark,
              ),
              const SizedBox(width: 9),
              _readerActionButton(
                tooltip: _hideAllVerseText ? 'إظهار الآيات' : 'إخفاء الآيات',
                icon: _hideAllVerseText
                    ? Icons.visibility_rounded
                    : Icons.visibility_off_rounded,
                active: _hideAllVerseText,
                onPressed: _toggleAllVerseText,
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _readerPlayButton() => Semantics(
    button: true,
    label: _audioPlaying ? 'إيقاف التلاوة مؤقتًا' : 'تشغيل التلاوة',
    child: GestureDetector(
      onTap: _audioLoading ? null : _playOrPauseSurah,
      onLongPress: () =>
          setState(() => _audioControlsExpanded = !_audioControlsExpanded),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 70,
        height: 70,
        decoration: BoxDecoration(
          color: const Color(0xFF24C968),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF24C968).withValues(alpha: .34),
              blurRadius: 18,
              spreadRadius: 2,
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: .13),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Center(
          child: _audioLoading
              ? const SizedBox(
                  width: 25,
                  height: 25,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2.5,
                  ),
                )
              : Icon(
                  _audioPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  size: 43,
                  color: Colors.white,
                ),
        ),
      ),
    ),
  );

  Widget _readerActionButton({
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
    bool active = false,
  }) => Tooltip(
    message: tooltip,
    child: Material(
      color: active
          ? AppColors.primary.withValues(alpha: .13)
          : Theme.of(context).colorScheme.surface,
      shape: const CircleBorder(),
      elevation: 3,
      shadowColor: Colors.black.withValues(alpha: .12),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox.square(
          dimension: 44,
          child: Icon(
            icon,
            size: 22,
            color: active
                ? AppColors.primary
                : Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    ),
  );

  Widget _expandedAudioPlayer(ColorScheme colors) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(12, 7, 12, 2),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    QuranReciter.verified[_reciterIndex].name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    'سورة ${_surahName(_audioSurah)} • تسجيل كامل',
                    style: TextStyle(
                      fontSize: 11,
                      color: colors.onSurface.withValues(alpha: .68),
                    ),
                  ),
                ],
              ),
            ),
            Text('${_audioRate}x', style: const TextStyle(fontSize: 12)),
          ],
        ),
        if (_audioDuration > Duration.zero)
          Row(
            children: [
              Text(
                _formatAudioTime(_audioPosition),
                style: const TextStyle(fontSize: 10),
              ),
              Expanded(
                child: Slider(
                  value: _audioPosition.inMilliseconds
                      .clamp(0, _audioDuration.inMilliseconds)
                      .toDouble(),
                  max: _audioDuration.inMilliseconds.toDouble(),
                  onChanged: (value) {
                    _audioPlayer?.seek(Duration(milliseconds: value.round()));
                  },
                ),
              ),
              Text(
                _formatAudioTime(_audioDuration),
                style: const TextStyle(fontSize: 10),
              ),
            ],
          )
        else
          LinearProgressIndicator(
            minHeight: 2,
            value: _audioLoading ? null : 0,
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton(
              tooltip: 'السورة السابقة',
              onPressed: _audioSurah > 1 ? () => _stepAudioSurah(-1) : null,
              icon: const Icon(Icons.skip_previous_rounded),
            ),
            IconButton(
              tooltip: 'إعدادات التلاوة',
              onPressed: _openReaderSettings,
              icon: const Icon(Icons.tune_rounded),
            ),
            IconButton.filled(
              tooltip: _audioPlaying ? 'إيقاف مؤقت' : 'استكمال التلاوة',
              onPressed: _audioLoading ? null : _playOrPauseSurah,
              style: IconButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
                fixedSize: const Size(54, 54),
              ),
              icon: _audioLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      _audioPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      size: 30,
                    ),
            ),
            IconButton(
              tooltip: 'إيقاف التلاوة',
              onPressed: _stopAudio,
              icon: const Icon(Icons.stop_circle_outlined),
            ),
            IconButton(
              tooltip: 'السورة التالية',
              onPressed: _audioSurah < 114 ? () => _stepAudioSurah(1) : null,
              icon: const Icon(Icons.skip_next_rounded),
            ),
          ],
        ),
      ],
    ),
  );

  String _formatAudioTime(Duration duration) {
    final minutes = duration.inMinutes.toString();
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Future<void> _stopAudio() async {
    await _audioPlayer?.stop();
    if (mounted) {
      setState(() {
        _audioPlaying = false;
        _audioHasSource = false;
        _audioPosition = Duration.zero;
      });
    }
  }

  Future<void> _stepAudioSurah(int step) async {
    final target = (_audioSurah + step).clamp(1, 114).toInt();
    if (target == _audioSurah) return;
    final resumePlayback = _audioPlaying;
    await _changeAudioSurah(target);
    if (resumePlayback) await _playOrPauseSurah();
  }

  Widget _sectionBody(Color paper, ColorScheme colors) => switch (_section) {
    _homeSection => _quranHome(colors),
    _readerSection => _reader(paper, colors),
    _surahSection => _surahIndex(colors),
    _recitationSection => _recitationPage(colors),
    _recitersSection => _recitersPage(colors),
    _tafsirSection => _studyPage(colors, tafsir: true),
    _translationSection => _studyPage(colors, tafsir: false),
    _searchSection => _searchView(colors),
    _memorizationSection => _memorizationPage(colors),
    _bookmarksSection => _bookmarksView(colors),
    _ => _tools(colors),
  };

  String get _sectionTitle => switch (_section) {
    _homeSection => 'القرآن الكريم',
    _readerSection => 'المصحف الشريف',
    _surahSection => 'فهرس السور',
    _recitationSection => 'التلاوة والاستماع',
    _recitersSection => 'القراء',
    _tafsirSection => 'التفسير والتدبر',
    _translationSection => 'ترجمة المعاني',
    _searchSection => 'البحث في القرآن',
    _memorizationSection => 'الحفظ والمراجعة',
    _bookmarksSection => 'العلامات والمفضلة',
    _ => 'الختمة والورد',
  };

  Widget _quranHome(ColorScheme colors) {
    final pageCount = _catalog?.pages.length ?? 604;
    final pageProgress = (_page / pageCount).clamp(0.0, 1.0);
    const shortcuts = <(String, IconData, int)>[
      ('التلاوة', Icons.headphones_rounded, _recitationSection),
      ('السور', Icons.list_alt_rounded, _surahSection),
      ('المصحف', Icons.auto_stories_rounded, _readerSection),
      ('البحث', Icons.search_rounded, _searchSection),
      ('الترجمة', Icons.translate_rounded, _translationSection),
      ('التفسير', Icons.menu_book_rounded, _tafsirSection),
      ('العلامات', Icons.bookmark_outline_rounded, _bookmarksSection),
      ('الحفظ والمراجعة', Icons.school_outlined, _memorizationSection),
      ('القراء', Icons.record_voice_over_rounded, _recitersSection),
      ('الختمة والورد', Icons.calendar_month_rounded, _toolsSection),
    ];
    return LayoutBuilder(
      builder: (context, constraints) => ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.gold.withValues(alpha: .72)),
              gradient: const LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [AppColors.primary, AppColors.cardTeal],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.auto_stories_rounded,
                  color: AppColors.gold,
                  size: 32,
                ),
                const SizedBox(height: 8),
                Text(
                  'القرآن الكريم',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'مصحف • تلاوة • تفسير • حفظ',
                  style: TextStyle(
                    color: AppColors.white.withValues(alpha: .8),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  color: AppColors.white,
                  child: ListTile(
                    leading: const Icon(
                      Icons.menu_book_rounded,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      'متابعة القراءة • ${_surahName(_surah)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.darkText,
                      ),
                    ),
                    subtitle: Text(
                      _catalog?.hasStructuredMetadata == true
                          ? 'صفحة ${_toArabic(_page)} • جزء ${_toArabic(_juz)} • آخر موضع محفوظ'
                          : _catalogLoading
                          ? 'جارٍ تجهيز المصحف…'
                          : 'آخر موضع محفوظ على هذا الجهاز',
                    ),
                    trailing: const Icon(
                      Icons.chevron_left_rounded,
                      color: AppColors.primary,
                    ),
                    onTap: () => setState(() => _section = _readerSection),
                  ),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: LinearProgressIndicator(
                    value: pageProgress,
                    minHeight: 6,
                    color: AppColors.gold,
                    backgroundColor: AppColors.white.withValues(alpha: .22),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'موضع القراءة: ${_toArabic(_page)} من ${_toArabic(pageCount)} صفحة',
                  style: TextStyle(
                    color: AppColors.white.withValues(alpha: .86),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: constraints.maxWidth >= 620 ? 4 : 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: constraints.maxWidth >= 620 ? 2.4 : 2.05,
            children: shortcuts
                .map(
                  (item) => Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => setState(() => _section = item.$3),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 17,
                              backgroundColor: AppColors.primary.withValues(
                                alpha: .1,
                              ),
                              child: Icon(
                                item.$2,
                                size: 19,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                item.$1,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          if (_catalog == null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: _catalogLoading ? null : _retryCatalogLoad,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('تعذر فتح المصحف؟ أعد المحاولة'),
              ),
            ),
        ],
      ),
    );
  }

  QuranVerse? get _studyVerse {
    final catalog = _catalog;
    if (catalog == null) return null;
    final key = _studyVerseKey;
    if (key != null) {
      final parts = key.split(':');
      if (parts.length == 2) {
        final surah = int.tryParse(parts[0]);
        final number = int.tryParse(parts[1]);
        if (surah != null && number != null) {
          final selected = catalog
              .surah(surah)
              ?.verses
              .where((verse) => verse.number == number)
              .firstOrNull;
          if (selected != null) return selected;
        }
      }
    }
    final location = catalog.locationForPage(_page);
    return location == null
        ? catalog.surah(_surah)?.verses.firstOrNull
        : catalog
              .surah(location.surah)
              ?.verses
              .where((verse) => verse.number == location.verse)
              .firstOrNull;
  }

  Future<void> _chooseStudyVerse() async {
    final catalog = _catalog;
    if (catalog == null) return;
    final current = _studyVerse;
    final surah = await showDialog<int>(
      context: context,
      builder: (_) => _QuranNumberDialog(
        label: 'رقم السورة',
        current: current?.surah ?? _surah,
        max: 114,
      ),
    );
    if (surah == null || !mounted) return;
    final count = catalog.surah(surah)?.verseCount ?? 1;
    final number = await showDialog<int>(
      context: context,
      builder: (_) => _QuranNumberDialog(
        label: 'رقم الآية',
        current: current?.surah == surah ? current!.number : 1,
        max: count,
      ),
    );
    if (number == null || !mounted) return;
    setState(() => _studyVerseKey = '$surah:$number');
  }

  Widget _studyPage(ColorScheme colors, {required bool tafsir}) {
    final verse = _studyVerse;
    if (verse == null) {
      return _emptyState(
        Icons.cloud_off_rounded,
        'المحتوى غير متاح',
        'تعذّر عرض الآية الآن. حاول مرة أخرى بعد لحظات.',
        colors,
      );
    }
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      tafsir
                          ? Icons.menu_book_rounded
                          : Icons.translate_rounded,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tafsir ? 'تفسير موثوق للآية' : 'ترجمة معاني الآية',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      tooltip: 'اختيار آية',
                      onPressed: _chooseStudyVerse,
                      icon: const Icon(Icons.tune_rounded),
                    ),
                  ],
                ),
                const Divider(),
                Text(
                  '${_surahName(verse.surah)} • الآية ${_toArabic(verse.number)}',
                  style: TextStyle(
                    color: colors.onSurface.withValues(alpha: .68),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                SelectableText.rich(
                  TextSpan(
                    children: hafsSpans(
                      normalizeUthmaniSukun(verse.text),
                      TextStyle(fontSize: _fontSize, height: 1.9),
                    ),
                  ),
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: MujahidFonts.hafs,
                    fontFamilyFallback: MujahidFonts.hafsFallback,
                    fontSize: _fontSize,
                    height: 1.9,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => _showQuranEncContent(verse, tafsir: tafsir),
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: Text(
                    tafsir ? 'عرض تفسير السعدي' : 'اختيار اللغة وعرض الترجمة',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: .07),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            tafsir
                ? 'اقرأ تفسير السعدي للآية، وتدبّر معانيها بهدوء.'
                : 'ترجمات معاني القرآن متاحة بلغات متعددة. والترجمة لا تحل محل النص العربي.',
            style: const TextStyle(height: 1.7),
          ),
        ),
      ],
    );
  }

  Widget _recitationPage(ColorScheme colors) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      _audioCard(colors),
      const SizedBox(height: 12),
      Card(
        child: Column(
          children: [
            ListTile(
              leading: const Icon(
                Icons.speed_rounded,
                color: AppColors.primary,
              ),
              title: const Text('سرعة التلاوة'),
              trailing: DropdownButton<double>(
                value: _audioRate,
                items: _supportedAudioRates
                    .map(
                      (rate) => DropdownMenuItem(
                        value: rate,
                        child: Text('${rate}x'),
                      ),
                    )
                    .toList(),
                onChanged: (rate) {
                  if (rate != null) _setAudioRate(rate);
                },
              ),
            ),
            SwitchListTile.adaptive(
              secondary: const Icon(
                Icons.repeat_rounded,
                color: AppColors.primary,
              ),
              title: const Text('تكرار السورة الحالية'),
              subtitle: const Text('إعادة التسجيل كاملًا بعد انتهائه'),
              value: _audioRepeatSurah,
              activeTrackColor: AppColors.primary,
              onChanged: _setAudioRepeatSurah,
            ),
          ],
        ),
      ),
      Card(
        child: ListTile(
          leading: const Icon(
            Icons.info_outline_rounded,
            color: AppColors.primary,
          ),
          title: const Text('التلاوة'),
          subtitle: const Text(
            'تحتاج التلاوة إلى اتصال بالإنترنت، والاختيارات المتاحة تسجيلات السور كاملة.',
          ),
        ),
      ),
    ],
  );

  Widget _recitersPage(ColorScheme colors) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      Card(
        child: ListTile(
          leading: const Icon(
            Icons.record_voice_over_rounded,
            color: AppColors.primary,
          ),
          title: const Text(
            'قراء متاحون',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          subtitle: Text('اختر قارئًا لتشغيل سورة ${_surahName(_audioSurah)}'),
        ),
      ),
      for (var index = 0; index < QuranReciter.verified.length; index++)
        Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: AppColors.primary.withValues(alpha: .1),
              child: Icon(
                index == _reciterIndex
                    ? Icons.graphic_eq_rounded
                    : Icons.person_outline_rounded,
                color: AppColors.primary,
              ),
            ),
            title: Text(
              QuranReciter.verified[index].name,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: const Text('تلاوة كاملة للسورة'),
            trailing: IconButton(
              tooltip: index == _reciterIndex && _audioPlaying
                  ? 'إيقاف مؤقت'
                  : 'تشغيل',
              icon: Icon(
                index == _reciterIndex && _audioPlaying
                    ? Icons.pause_circle_filled_rounded
                    : Icons.play_circle_fill_rounded,
                color: AppColors.primary,
                size: 30,
              ),
              onPressed: () async {
                if (index != _reciterIndex) await _setAudioReciter(index);
                await _playOrPauseSurah();
              },
            ),
            onTap: () => _setAudioReciter(index),
          ),
        ),
      Padding(
        padding: const EdgeInsets.all(10),
        child: Text(
          'تحتاج التلاوة إلى اتصال بالإنترنت. قد تختلف السور المتاحة حسب القارئ.',
          style: TextStyle(
            color: colors.onSurface.withValues(alpha: .7),
            fontSize: 12,
            height: 1.6,
          ),
        ),
      ),
    ],
  );

  Widget _memorizationPage(ColorScheme colors) {
    QuranVerse? verseFor(String key) {
      final parts = key.split(':');
      if (parts.length != 2) return null;
      final surah = int.tryParse(parts[0]);
      final number = int.tryParse(parts[1]);
      if (surah == null || number == null) return null;
      return _catalog
          ?.surah(surah)
          ?.verses
          .where((item) => item.number == number)
          .firstOrNull;
    }

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        _memorizationCard(colors),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: () => setState(() => _section = _readerSection),
          icon: const Icon(Icons.menu_book_rounded),
          label: const Text('الانتقال للمصحف لتحديد آيات الحفظ'),
        ),
        if (_reviewVerses.isNotEmpty) ...[
          const ListTile(
            title: Text(
              'قائمة المراجعة',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          for (final key in _reviewVerses)
            Builder(
              builder: (context) {
                final verse = verseFor(key);
                return Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.replay_circle_filled_outlined,
                      color: AppColors.primary,
                    ),
                    title: HafsText(
                      verse?.text ?? 'مرجع آية محفوظة',
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(fontSize: 16, height: 1.7),
                    ),
                    subtitle: Text(
                      verse == null
                          ? key
                          : '${_surahName(verse.surah)} • الآية ${_toArabic(verse.number)}',
                    ),
                    onTap: verse == null ? null : () => _goToVerse(verse),
                  ),
                );
              },
            ),
        ],
        if (_memorizedVerses.isNotEmpty) ...[
          const ListTile(
            title: Text(
              'آيات مسجلة للحفظ',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          for (final key in _memorizedVerses.take(30))
            Builder(
              builder: (context) {
                final verse = verseFor(key);
                return Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.check_circle_outline_rounded,
                      color: AppColors.primary,
                    ),
                    title: HafsText(
                      verse?.text ?? 'مرجع آية محفوظة',
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(fontSize: 16, height: 1.7),
                    ),
                    subtitle: Text(
                      verse == null
                          ? key
                          : '${_surahName(verse.surah)} • الآية ${_toArabic(verse.number)}',
                    ),
                    onTap: verse == null ? null : () => _goToVerse(verse),
                  ),
                );
              },
            ),
        ],
      ],
    );
  }

  Widget _reader(Color paper, ColorScheme colors) {
    final viewport = MediaQuery.sizeOf(context);
    final compact = viewport.width < 600 || viewport.height < 650;
    return ColoredBox(
      color: paper,
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 8 : 18,
              3,
              compact ? 8 : 18,
              2,
            ),
            child: _surahPlaque(colors, compact: compact),
          ),
          Expanded(
            child: _catalog == null
                ? _catalogLoading
                      ? Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: AppColors.primary,
                            ),
                          ),
                        )
                      : _missingSource(colors)
                : _catalog?.hasStructuredMetadata == true && _displayPages
                ? Directionality(
                    textDirection: TextDirection.rtl,
                    child: PageView.builder(
                      key: const PageStorageKey<String>('quran.mushaf.pages'),
                      controller: _mushafPageController,
                      reverse: false,
                      physics: const PageScrollPhysics(),
                      allowImplicitScrolling: true,
                      itemCount: _catalog!.pages.length,
                      onPageChanged: (index) =>
                          _setPage(index + 1, fromSwipe: true),
                      itemBuilder: (context, index) =>
                          _pageVerses(colors, page: index + 1),
                    ),
                  )
                : _surahVerses(colors),
          ),
        ],
      ),
    );
  }

  Widget _surahPlaque(ColorScheme colors, {required bool compact}) =>
      _surahFrame(
        _surahName(_surah),
        compact: compact,
        subtitle: _catalog?.hasStructuredMetadata == true
            ? 'الجزء ${_toArabic(_juz)}  •  صفحة ${_toArabic(_page)}'
            : null,
      );

  Widget _surahFrame(String name, {required bool compact, String? subtitle}) =>
      CustomPaint(
        painter: _QuranOttomanSurahFramePainter(
          primary: _readerInk,
          gold: _readerInk,
          paper: paperColor(Theme.of(context).colorScheme),
        ),
        child: SizedBox(
          width: double.infinity,
          height: compact ? 58 : 68,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 62, vertical: 5),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'سُورَةُ $name',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'QuranUthmani',
                      fontSize: compact ? 19 : 22,
                      fontWeight: FontWeight.w500,
                      color: _readerInk,
                      height: 1.2,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: compact ? 9 : 10,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );

  Color paperColor(ColorScheme colors) => _comfort
      ? const Color(0xFFF6F0DF)
      : Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF172D2C)
      : const Color(0xFFFFFEFA);

  Color get _readerInk => Theme.of(context).brightness == Brightness.dark
      ? Colors.white
      : const Color(0xFF111111);

  Future<void> _retryCatalogLoad() async {
    setState(() => _catalogLoading = true);
    await _loadCatalog();
  }

  Widget _missingSource(ColorScheme colors) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.menu_book_rounded,
            size: 42,
            color: AppColors.primary.withValues(alpha: .48),
          ),
          const SizedBox(height: 16),
          Text(
            'تعذّر فتح المصحف',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: _fontSize * .62,
              fontWeight: FontWeight.w700,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'حاول مرة أخرى بعد لحظات.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.8,
              color: colors.onSurface.withValues(alpha: .64),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _retryCatalogLoad,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('إعادة المحاولة'),
          ),
        ],
      ),
    ),
  );

  Widget _pageVerses(ColorScheme colors, {required int page}) {
    final catalog = _catalog!;
    if (!catalog.hasStructuredMetadata) return _surahVerses(colors);
    final verses = catalog.versesForPage(page);
    if (verses.isEmpty) return _missingSource(colors);
    final spans = <InlineSpan>[];
    var firstSurah = verses.first.surah;
    for (final verse in verses) {
      if (verse.number == 1 && verse.surah != firstSurah) {
        firstSurah = verse.surah;
        spans.add(
          WidgetSpan(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: _surahFrame(_surahName(verse.surah), compact: true),
            ),
          ),
        );
      }
      if (verse.number == 1 && verse.bismillah != null) {
        spans.addAll(
          hafsSpans(
            '${normalizeUthmaniSukun(verse.bismillah!)}\n',
            TextStyle(
              fontSize: _fontSize * .82,
              height: 1.75,
              color: colors.onSurface,
            ),
          ),
        );
      }
      spans.add(
        TextSpan(
          recognizer: _verseTapRecognizers.putIfAbsent(
            _verseKey(verse),
            () =>
                TapGestureRecognizer()..onTap = () => _openVerseActions(verse),
          ),
          children: hafsSpans(
            _displayVerseText(verse),
            TextStyle(
              fontSize: _fontSize,
              height: 1.75,
              color: colors.onSurface,
              backgroundColor:
                  _favorites.contains(_verseKey(verse)) ||
                      _selectedVerseKey == _verseKey(verse)
                  ? AppColors.gold.withValues(alpha: .18)
                  : null,
            ),
          ),
        ),
      );
      spans.add(const TextSpan(text: ' '));
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: _ayahNumberMarker(verse, size: 27),
          ),
        ),
      );
      spans.add(const TextSpan(text: '  '));
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
      physics: const BouncingScrollPhysics(),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Text.rich(
          TextSpan(children: spans),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: MujahidFonts.hafs,
            fontFamilyFallback: MujahidFonts.hafsFallback,
            fontSize: _fontSize,
            height: 1.75,
            color: colors.onSurface,
          ),
        ),
      ),
    );
  }

  Widget _surahVerses(ColorScheme colors) {
    final verses = _catalog!.versesForSurah(_surah);
    if (verses.isEmpty) return _missingSource(colors);
    return ListView.builder(
      controller: _surahScrollController,
      // Large cache lets verse-search navigation bring any ayah into view.
      // ignore: deprecated_member_use
      cacheExtent: 100000,
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
      itemCount: verses.length,
      itemBuilder: (context, index) {
        final verse = verses[index];
        final key = _verseKey(verse);
        final selected = _selectedVerseKey == key;
        final favorite = _favorites.contains(key);
        final verseKey = _verseKeys.putIfAbsent(key, GlobalKey.new);
        return Container(
          key: verseKey,
          margin: const EdgeInsets.symmetric(vertical: 5),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.gold.withValues(alpha: .22)
                : favorite
                ? AppColors.gold.withValues(alpha: .10)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              if (verse.number == 1 && verse.bismillah != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: HafsText(
                    normalizeUthmaniSukun(verse.bismillah!),
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontSize: _fontSize * .86,
                      height: 1.7,
                      color: colors.onSurface,
                    ),
                  ),
                ),
              InkWell(
                key: ValueKey('quran.verse.row.$key'),
                onTap: () => _openVerseActions(verse),
                borderRadius: BorderRadius.circular(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: HafsText(
                        _displayVerseText(verse),
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.justify,
                        style: TextStyle(
                          fontSize: _fontSize,
                          height: 1.75,
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: _ayahNumberMarker(verse, size: 31),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _verseKey(QuranVerse verse) => '${verse.surah}:${verse.number}';

  String _displayVerseText(QuranVerse verse) {
    final shouldHide =
        _hideAllVerseText ||
        (_hideMemorizedVerses && _memorizedVerses.contains(_verseKey(verse)));
    if (!shouldHide) return normalizeUthmaniSukun(verse.text);
    final visibleLetters = verse.text
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
        .replaceAll(RegExp(r'\s+'), '')
        .runes
        .length
        .clamp(4, 90);
    return List.filled(visibleLetters, 'ـ').join();
  }

  Widget _ayahNumberMarker(QuranVerse verse, {double size = 34}) => InkWell(
    key: ValueKey('quran.verse.marker.${_verseKey(verse)}'),
    onTap: () => _openVerseActions(verse),
    customBorder: const CircleBorder(),
    child: CustomPaint(
      painter: _QuranAyahRosettePainter(primary: _readerInk, gold: _readerInk),
      child: SizedBox.square(
        dimension: size,
        child: Center(
          child: Text(
            _toArabic(verse.number),
            style: TextStyle(
              fontFamily: 'QuranUthmani',
              fontSize: size * .43,
              height: 1,
              color: _readerInk,
            ),
          ),
        ),
      ),
    ),
  );

  Future<void> _openVerseActions(QuranVerse verse) async {
    setState(() => _studyVerseKey = _verseKey(verse));
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      barrierColor: Colors.black.withValues(alpha: .48),
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .72,
        minChildSize: .42,
        maxChildSize: .92,
        builder: (context, controller) => SafeArea(
          top: false,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Column(
              children: [
                _verseActionHeader(sheetContext, verse),
                Divider(
                  height: 1,
                  color: Theme.of(context).dividerColor.withValues(alpha: .5),
                ),
                Expanded(
                  child: ListView(
                    controller: controller,
                    padding: EdgeInsets.zero,
                    children: [
                      _verseActionTile(
                        'استمع',
                        Icons.play_arrow_rounded,
                        'يتوفر تسجيل السورة كاملة من القارئ المختار',
                        () {
                          Navigator.pop(sheetContext);
                          _playSelectedVerse(verse);
                        },
                      ),
                      _verseActionTile(
                        'ترجمة',
                        Icons.translate_rounded,
                        null,
                        () {
                          Navigator.pop(sheetContext);
                          _showQuranEncContent(verse, tafsir: false);
                        },
                      ),
                      _verseActionTile(
                        'تفسير',
                        Icons.menu_book_rounded,
                        null,
                        () {
                          Navigator.pop(sheetContext);
                          _showQuranEncContent(verse, tafsir: true);
                        },
                      ),
                      _verseActionTile(
                        'أضف إشارة مرجعية',
                        Icons.bookmark_border_rounded,
                        null,
                        () {
                          Navigator.pop(sheetContext);
                          _addVerseBookmark(verse);
                        },
                      ),
                      _verseActionTile(
                        'المتشابهات',
                        Icons.library_books_outlined,
                        null,
                        () {
                          Navigator.pop(sheetContext);
                          _showSimilarVersesUnavailable(verse, four: false);
                        },
                      ),
                      _verseActionTile(
                        'راجع 4 آيات متشابهة',
                        Icons.fact_check_outlined,
                        null,
                        () {
                          Navigator.pop(sheetContext);
                          _showSimilarVersesUnavailable(verse, four: true);
                        },
                      ),
                      _verseActionTile(
                        'نسخ',
                        Icons.copy_all_outlined,
                        null,
                        () {
                          Navigator.pop(sheetContext);
                          _copyVerse(verse);
                        },
                      ),
                      _verseActionTile('شارك', Icons.share_outlined, null, () {
                        Navigator.pop(sheetContext);
                        _shareVerse(verse);
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _verseActionHeader(BuildContext sheetContext, QuranVerse verse) =>
      SizedBox(
        height: 66,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: IconButton(
                key: const ValueKey('quran.verseActions.close'),
                tooltip: 'إغلاق',
                onPressed: () => Navigator.pop(sheetContext),
                icon: Icon(
                  Icons.close_rounded,
                  color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 56, end: 18),
              child: Text(
                '${_surahName(verse.surah)} - الآية ${_toArabic(verse.number)}',
                key: const ValueKey('quran.verseActions.title'),
                textDirection: TextDirection.rtl,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );

  Widget _verseActionTile(
    String title,
    IconData icon,
    String? subtitle,
    VoidCallback onTap,
  ) => Column(
    children: [
      ListTile(
        key: ValueKey('quran.verseActions.$title'),
        minVerticalPadding: 8,
        contentPadding: const EdgeInsetsDirectional.fromSTEB(22, 0, 22, 0),
        leading: Icon(
          icon,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        title: Text(title, textAlign: TextAlign.right),
        subtitle: subtitle == null
            ? null
            : Text(subtitle, textAlign: TextAlign.right),
        onTap: onTap,
      ),
      Divider(
        height: 1,
        indent: 22,
        endIndent: 22,
        color: Theme.of(context).dividerColor.withValues(alpha: .42),
      ),
    ],
  );

  Future<void> _playSelectedVerse(QuranVerse verse) async {
    await _changeAudioSurah(verse.surah);
    await _playOrPauseSurah();
    if (mounted) {
      _message('بدأت تلاوة سورة ${_surahName(verse.surah)}.');
    }
  }

  void _showSimilarVersesUnavailable(QuranVerse verse, {required bool four}) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(four ? 'مراجعة المتشابهات' : 'المتشابهات'),
        content: Text(
          'لا توجد آيات متشابهة موثقة معروضة لهذه الآية الآن.',
          textDirection: TextDirection.rtl,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  Future<void> _shareVerse(QuranVerse verse) async {
    final text =
        '${normalizeUthmaniSukun(verse.text)}\n${_surahName(verse.surah)} - الآية ${_toArabic(verse.number)}';
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, subject: 'مشاركة آية من القرآن الكريم'),
      );
    } catch (_) {
      if (mounted) _message('تعذر فتح نافذة المشاركة على هذا الجهاز.');
    }
  }

  Future<void> _showQuranEncContent(
    QuranVerse verse, {
    required bool tafsir,
  }) async {
    final language = tafsir ? 'ar' : await _chooseTranslationLanguage();
    if (language == null || !mounted) return;
    try {
      final editions = tafsir
          ? await _quranEnc.tafsirs('ar')
          : await _quranEnc.translations(language);
      if (!mounted || editions.isEmpty) {
        if (mounted) _message('لا توجد خيارات عرض متاحة الآن.');
        return;
      }
      final preferred = tafsir
          ? _tafsirEdition
          : _translationEditions[language];
      final chosen = await showDialog<QuranEncEdition>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(tafsir ? 'اختر التفسير' : 'اختر ترجمة المعاني'),
          content: SizedBox(
            width: 420,
            child: ListView(
              shrinkWrap: true,
              children: editions
                  .map(
                    (edition) => ListTile(
                      title: Text(edition.title),
                      subtitle: Text(
                        'الإصدار ${edition.version}${edition.author.isEmpty ? '' : ' • ${edition.author}'}',
                      ),
                      trailing: Icon(
                        (preferred ?? editions.first.key) == edition.key
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color: AppColors.primary,
                      ),
                      onTap: () => Navigator.pop(dialogContext, edition),
                    ),
                  )
                  .toList(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إلغاء'),
            ),
          ],
        ),
      );
      if (chosen == null || !mounted) return;
      final prefs = await SharedPreferences.getInstance();
      if (tafsir) {
        _tafsirEdition = chosen.key;
        await prefs.setString(_tafsirEditionKey, chosen.key);
      } else {
        _translationEditions[language] = chosen.key;
        await prefs.setString(
          _translationEditionKeys,
          jsonEncode(_translationEditions),
        );
      }
      if (mounted) {
        _contentLoadingDialogOpen = true;
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => const AlertDialog(
            content: Row(
              children: [
                CircularProgressIndicator(),
                SizedBox(width: 18),
                Text('جارٍ تجهيز المحتوى…'),
              ],
            ),
          ),
        );
      }
      final passages = tafsir
          ? await _quranEnc.tafsir(
              edition: chosen,
              surah: verse.surah,
              verse: verse.number,
            )
          : [
              await _quranEnc.translation(
                edition: chosen,
                surah: verse.surah,
                verse: verse.number,
              ),
            ];
      if (mounted && _contentLoadingDialogOpen) {
        Navigator.of(context, rootNavigator: true).pop();
        _contentLoadingDialogOpen = false;
      }
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            tafsir
                ? 'تفسير الآية ${_toArabic(verse.number)}'
                : 'ترجمة معاني الآية ${_toArabic(verse.number)}',
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!tafsir)
                  const Text(
                    'هذه ترجمة لمعاني القرآن وليست بديلًا عن النص العربي.',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                for (final passage in passages) ...[
                  if (tafsir)
                    Text(
                      'مقطع التفسير: ${passage.verseRange}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  const SizedBox(height: 8),
                  SelectableText(
                    passage.text,
                    textDirection: tafsir
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    style: const TextStyle(height: 1.8),
                  ),
                  if (passage.footnotes.isNotEmpty) ...[
                    const Divider(height: 24),
                    const Text(
                      'الحواشي',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    SelectableText(
                      passage.footnotes,
                      textDirection: TextDirection.ltr,
                    ),
                  ],
                ],
                const Divider(height: 24),
                Text(
                  '${chosen.title} • الإصدار ${chosen.version}',
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (mounted && _contentLoadingDialogOpen) {
        Navigator.of(context, rootNavigator: true).pop();
        _contentLoadingDialogOpen = false;
      }
      if (mounted) {
        _message('تعذّر عرض المحتوى. تحقّق من اتصالك وحاول مجددًا.');
      }
    }
  }

  Future<String?> _chooseTranslationLanguage() => showDialog<String>(
    context: context,
    builder: (dialogContext) => SimpleDialog(
      title: const Text('لغة ترجمة المعاني'),
      children:
          const [
                ('en', 'English — الإنجليزية'),
                ('fr', 'Français — الفرنسية'),
                ('tr', 'Türkçe — التركية'),
                ('es', 'Español — الإسبانية'),
                ('de', 'Deutsch — الألمانية'),
              ]
              .map(
                (entry) => SimpleDialogOption(
                  onPressed: () => Navigator.pop(dialogContext, entry.$1),
                  child: Text(entry.$2),
                ),
              )
              .toList(),
    ),
  );

  Future<void> _toggleFavorite(QuranVerse verse) async {
    final key = _verseKey(verse);
    setState(() {
      if (!_favorites.add(key)) _favorites.remove(key);
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_favoritesKey, _favorites.toList());
  }

  // Retained for existing memorization state integrations in the Quran area.
  // ignore: unused_element
  Future<void> _toggleMemorized(QuranVerse verse) async {
    final key = _verseKey(verse);
    setState(() {
      if (!_memorizedVerses.add(key)) _memorizedVerses.remove(key);
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_memorizedVersesKey, _memorizedVerses.toList());
  }

  // Retained for existing review state integrations in the Quran area.
  // ignore: unused_element
  Future<void> _toggleReview(QuranVerse verse) async {
    final key = _verseKey(verse);
    setState(() {
      if (!_reviewVerses.add(key)) _reviewVerses.remove(key);
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_reviewVersesKey, _reviewVerses.toList());
  }

  Future<void> _addVerseBookmark(QuranVerse verse) async {
    final key = 'verse:${_verseKey(verse)}';
    setState(() {
      if (!_bookmarks.contains(key)) _bookmarks = [..._bookmarks, key];
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_bookmarksKey, _bookmarks);
    if (mounted) _message('حُفظت علامة الآية المرجعية');
  }

  Future<void> _copyVerse(QuranVerse verse) async {
    await Clipboard.setData(
      ClipboardData(
        text:
            '${normalizeUthmaniSukun(verse.text)}  (${_surahName(verse.surah)}، الآية ${_toArabic(verse.number)})',
      ),
    );
    if (mounted) _message('نُسخت الآية مع مرجعها');
  }

  // Retained for existing note storage integrations in the Quran area.
  // ignore: unused_element
  Future<void> _editVerseNote(QuranVerse verse) async {
    final key = _verseKey(verse);
    final note = await showDialog<String>(
      context: context,
      builder: (_) => _QuranNoteDialog(
        title:
            'ملاحظة على ${_surahName(verse.surah)} ${_toArabic(verse.number)}',
        initialValue: _verseNotes[key] ?? '',
      ),
    );
    if (note == null) return;
    setState(() {
      if (note.isEmpty) {
        _verseNotes.remove(key);
      } else {
        _verseNotes[key] = note;
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_notesKey, jsonEncode(_verseNotes));
  }

  Widget _surahIndex(ColorScheme colors) {
    final names = List.generate(114, (i) => _surahName(i + 1));
    final query = _surahFilter.trim().toLowerCase();
    final filtered = names.indexed.where((entry) {
      final data = _catalog?.surah(entry.$1 + 1);
      return entry.$2.contains(_surahFilter.trim()) ||
          (data?.englishName?.toLowerCase().contains(query) ?? false) ||
          (data?.transliteratedName?.toLowerCase().contains(query) ?? false);
    }).toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: TextField(
            onChanged: (value) => setState(() => _surahFilter = value),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              hintText: 'ابحث عن اسم سورة',
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            itemCount: filtered.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final entry = filtered[i];
              final surahData = _catalog?.surah(entry.$1 + 1);
              final revelation = switch (surahData?.revelationType) {
                'Meccan' => 'مكية',
                'Medinan' => 'مدنية',
                _ => null,
              };
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.primary.withValues(alpha: .1),
                  child: Text(
                    _toArabic(entry.$1 + 1),
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                title: Text(
                  entry.$2,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  surahData == null
                      ? 'تعذّر عرض تفاصيل السورة'
                      : [
                          ?surahData.englishName,
                          ?surahData.transliteratedName,
                          '${_toArabic(surahData.verseCount)} آية',
                          ?revelation,
                        ].join(' • '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: _surah == entry.$1 + 1
                    ? const Icon(Icons.check_circle, color: AppColors.primary)
                    : const Icon(Icons.chevron_left_rounded),
                onTap: () {
                  _setSurah(entry.$1 + 1);
                  setState(() => _section = _readerSection);
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _searchView(ColorScheme colors) {
    final available = _catalog != null;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
          child: TextField(
            enabled: available,
            onChanged: (value) {
              final catalog = _catalog;
              if (catalog == null) return;
              final query = value.trim();
              final reference = RegExp(
                r'^(\d{1,3})\s*[:：]\s*(\d{1,3})$',
              ).firstMatch(query);
              final exact = reference == null
                  ? null
                  : catalog
                        .surah(int.parse(reference.group(1)!))
                        ?.verses
                        .where(
                          (verse) =>
                              verse.number == int.parse(reference.group(2)!),
                        )
                        .firstOrNull;
              final querySurah = reference == null
                  ? catalog.surahs
                        .where((surah) => surah.name.contains(query))
                        .firstOrNull
                  : null;
              setState(() {
                _searchQuery = value;
                _searchResults = query.isEmpty
                    ? []
                    : exact != null
                    ? [exact]
                    : reference != null
                    ? []
                    : querySurah != null
                    ? querySurah.verses.take(1).toList()
                    : catalog.search(
                        query,
                        ignoreDiacritics: _ignoreDiacritics,
                      );
              });
            },
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              hintText: 'كلمة أو عبارة أو رقم السورة:الآية',
              helperText: available
                  ? 'اكتب كلمة أو مرجع آية'
                  : 'البحث غير متاح الآن',
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        SwitchListTile(
          title: const Text('تجاهل التشكيل في البحث'),
          value: _ignoreDiacritics,
          onChanged: available
              ? (value) => setState(() {
                  _ignoreDiacritics = value;
                  _searchResults = _catalog!.search(
                    _searchQuery,
                    ignoreDiacritics: value,
                  );
                })
              : null,
        ),
        if (!available)
          Expanded(
            child: _emptyState(
              Icons.search_off_rounded,
              'تعذّر فتح البحث',
              'أعد فتح المصحف ثم حاول مرة أخرى.',
              colors,
            ),
          )
        else
          Expanded(
            child: _searchResults.isEmpty
                ? _emptyState(
                    Icons.manage_search_rounded,
                    'ابدأ بكتابة كلمة أو مرجع آية',
                    'تظهر النتائج مع السورة ورقم الآية، ويمكن فتح موضعها في المصحف.',
                    colors,
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    itemCount: _searchResults.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final verse = _searchResults[index];
                      return ListTile(
                        title: HafsText(
                          normalizeUthmaniSukun(verse.text),
                          textDirection: TextDirection.rtl,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 18, height: 1.8),
                        ),
                        subtitle: Text(
                          '${_surahName(verse.surah)} • الآية ${_toArabic(verse.number)}',
                        ),
                        trailing: const Icon(Icons.chevron_left_rounded),
                        onTap: () => _goToVerse(verse),
                      );
                    },
                  ),
          ),
      ],
    );
  }

  Future<void> _goToVerse(QuranVerse verse) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final location = _catalog?.locationForVerse(verse.surah, verse.number);
    if (location == null && _catalog == null) return;
    await _changeAudioSurah(verse.surah);
    if (_catalog?.hasStructuredMetadata != true && _surah != verse.surah) {
      _verseKeys.clear();
    }
    setState(() {
      if (location != null) {
        _page = location.page;
        _surah = location.surah;
        _juz = location.juz;
        _hizb = location.hizb;
        _quarter = location.quarter;
      } else {
        _surah = verse.surah;
      }
      _selectedVerseKey = _verseKey(verse);
      _studyVerseKey = _verseKey(verse);
      _section = _readerSection;
    });
    await _saveLocation();
    if (_catalog?.hasStructuredMetadata != true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final targetContext = _verseKeys[_verseKey(verse)]?.currentContext;
        if (targetContext != null) {
          Scrollable.ensureVisible(
            targetContext,
            duration: const Duration(milliseconds: 300),
            alignment: .25,
          );
        }
      });
    }
  }

  Widget _bookmarksView(ColorScheme colors) {
    if (_bookmarks.isEmpty &&
        _favorites.isEmpty &&
        _verseNotes.isEmpty &&
        _reviewVerses.isEmpty) {
      return _emptyState(
        Icons.bookmark_border_rounded,
        'لا توجد علامات محفوظة',
        'احفظ موضع قراءة أو أضف آية للمفضلة أو لقائمة المراجعة.',
        colors,
      );
    }
    final favoriteVerses = _favorites
        .map((key) {
          final parts = key.split(':');
          if (parts.length != 2) return null;
          final surah = int.tryParse(parts[0]);
          final number = int.tryParse(parts[1]);
          if (surah == null || number == null) return null;
          return _catalog
              ?.surah(surah)
              ?.verses
              .where((verse) => verse.number == number)
              .firstOrNull;
        })
        .whereType<QuranVerse>()
        .toList();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (_bookmarks.isNotEmpty) ...[
          const ListTile(
            title: Text(
              'مواضع القراءة',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          for (final item in _bookmarks)
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.bookmark_added_outlined,
                  color: AppColors.primary,
                ),
                title: Text(_bookmarkLabel(item)),
                subtitle: const Text('علامة موضع قراءة محفوظة على هذا الجهاز'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'تسمية العلامة',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _renameBookmark(item),
                    ),
                    IconButton(
                      tooltip: 'حذف العلامة',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _removeBookmark(item),
                    ),
                  ],
                ),
                onTap: () => _restoreBookmark(item),
              ),
            ),
        ],
        if (_favorites.isNotEmpty) ...[
          const ListTile(
            title: Text(
              'الآيات المفضلة',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          for (final key in _favorites)
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.favorite_rounded,
                  color: AppColors.primary,
                ),
                title: Text(
                  favoriteVerses
                          .where((verse) => _verseKey(verse) == key)
                          .firstOrNull
                          ?.text ??
                      'آية محفوظة • $key',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  favoriteVerses
                              .where((verse) => _verseKey(verse) == key)
                              .firstOrNull ==
                          null
                      ? 'النص غير متاح الآن'
                      : '${_surahName(int.parse(key.split(':')[0]))} • الآية ${_toArabic(int.parse(key.split(':')[1]))}',
                ),
                trailing: IconButton(
                  tooltip: 'إزالة من المفضلة',
                  icon: const Icon(Icons.bookmark_remove_outlined),
                  onPressed: () async {
                    final parts = key.split(':');
                    final surah = int.tryParse(parts.first);
                    final number = parts.length > 1
                        ? int.tryParse(parts[1])
                        : null;
                    if (surah != null && number != null) {
                      await _toggleFavorite(
                        QuranVerse(surah: surah, number: number, text: ''),
                      );
                    }
                  },
                ),
              ),
            ),
        ],
        if (_reviewVerses.isNotEmpty) ...[
          const ListTile(
            title: Text(
              'آيات للمراجعة',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          for (final key in _reviewVerses)
            Builder(
              builder: (context) {
                final parts = key.split(':');
                final surah = int.tryParse(parts.first);
                final verseNumber = parts.length > 1
                    ? int.tryParse(parts[1])
                    : null;
                final verse = surah == null || verseNumber == null
                    ? null
                    : _catalog
                          ?.surah(surah)
                          ?.verses
                          .where((item) => item.number == verseNumber)
                          .firstOrNull;
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.replay_circle_filled_outlined),
                    title: Text(
                      verse?.text ?? 'آية للمراجعة • $key',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      surah == null || verseNumber == null
                          ? key
                          : '${_surahName(surah)} • الآية ${_toArabic(verseNumber)}',
                    ),
                    onTap: verse == null ? null : () => _goToVerse(verse),
                  ),
                );
              },
            ),
        ],
        if (_verseNotes.isNotEmpty)
          const ListTile(
            title: Text(
              'ملاحظاتك',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        for (final entry in _verseNotes.entries)
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.note_alt_outlined,
                color: AppColors.primary,
              ),
              title: Text('مرجع الآية ${entry.key}'),
              subtitle: Text(entry.value),
            ),
          ),
      ],
    );
  }

  String get _todayKey => QuranWirdStore.dayKeyFor(DateTime.now());

  Future<void> _setKhatmaDays(int? value) async {
    if (value == null) return;
    setState(() {
      _khatmaDays = value;
      _khatmaStartDay = _todayKey;
      _completedWirdDays.clear();
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_khatmaDaysKey, value);
    await prefs.setString(_khatmaStartKey, _khatmaStartDay);
    await prefs.setStringList(QuranWirdStore.storageKey, []);
  }

  Future<void> _toggleWirdComplete() async {
    if (_catalog == null) return;
    final toggle = QuranWirdStore.toggle(
      completedDays: _completedWirdDays,
      now: DateTime.now(),
      khatmaDays: _khatmaDays,
      hasStructuredPages: _catalog?.hasStructuredMetadata == true,
      recorder: _routineRecorder,
    );
    // The store mutates the set synchronously before its first await.
    setState(() {});
    await toggle;
  }

  Future<void> _playOrPauseSurah() async {
    if (_audioLoading) return;
    try {
      await _audioChangeFuture;
      if (_audioPlaying) {
        await _audioPlayer?.pause();
        return;
      }
      setState(() => _audioLoading = true);
      final reciter = QuranReciter.verified[_reciterIndex];
      final uri = reciter.audioForSurah(_audioSurah);
      final player = _audioPlayer ??= AudioPlayer();
      if (!_audioListenersSet) {
        // Keep the completed source alive so seek(0) + resume can replay it.
        // The default ReleaseMode.release clears the source before the
        // completion callback gets a chance to repeat the surah.
        await player.setReleaseMode(ReleaseMode.stop);
        _audioListenersSet = true;
        player.onPlayerStateChanged.listen((state) {
          if (mounted) {
            setState(() => _audioPlaying = state == PlayerState.playing);
          }
        });
        player.onPositionChanged.listen((position) {
          if (mounted) setState(() => _audioPosition = position);
        });
        player.onDurationChanged.listen((duration) {
          if (mounted) setState(() => _audioDuration = duration);
        });
        player.onPlayerComplete.listen((_) {
          if (_audioRepeatSurah) {
            unawaited(_repeatCompletedSurah(player));
          } else if (mounted) {
            unawaited(_playFollowingSurah(player));
          }
        });
      }
      if (_audioHasSource) {
        await player.resume();
      } else {
        if (mounted) {
          setState(() {
            _audioPosition = Duration.zero;
            _audioDuration = Duration.zero;
          });
        }
        await player.play(UrlSource(uri.toString()));
        if (_audioRate != 1) await player.setPlaybackRate(_audioRate);
        _audioHasSource = true;
      }
      if (mounted) setState(() => _audioLoading = false);
    } catch (_) {
      _audioHasSource = false;
      if (mounted) {
        setState(() {
          _audioLoading = false;
          _audioPlaying = false;
        });
        _message('تعذر تشغيل التلاوة. قد يكون الاتصال أو التسجيل غير متاح.');
      }
    }
  }

  Future<void> _repeatCompletedSurah(AudioPlayer player) async {
    try {
      await player.seek(Duration.zero);
      await player.resume();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _audioPlaying = false;
        _audioHasSource = false;
      });
      _message('تعذّر إعادة السورة. اضغطي تشغيل للمحاولة مرة أخرى.');
    }
  }

  Future<void> _playFollowingSurah(AudioPlayer player) async {
    if (_audioSurah >= 114) {
      if (mounted) {
        setState(() {
          _audioPlaying = false;
          _audioHasSource = false;
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _audioSurah++;
      _audioPlaying = false;
      _audioHasSource = false;
      _audioPosition = Duration.zero;
      _audioDuration = Duration.zero;
    });
    await player.stop();
    if (mounted) await _playOrPauseSurah();
  }

  Future<void> _selectAndScheduleWirdReminder(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    if (!enabled) {
      await _dailyReminder.cancel();
      await prefs.setBool(_dailyReminderEnabledKey, false);
      if (mounted) setState(() => _dailyReminderEnabled = false);
      return;
    }
    try {
      if (!await _dailyReminder.requestPermission()) {
        if (mounted) {
          _message('لم يُمنح إذن الإشعارات. يمكنك تفعيله من إعدادات الجهاز.');
        }
        return;
      }
      if (!mounted) return;
      final selected = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(
          hour: _dailyReminderHour,
          minute: _dailyReminderMinute,
        ),
        helpText: 'اختر موعد تذكير الورد اليومي',
      );
      if (selected == null) return;
      await _dailyReminder.scheduleDaily(
        hour: selected.hour,
        minute: selected.minute,
      );
      await prefs.setBool(_dailyReminderEnabledKey, true);
      await prefs.setInt(_dailyReminderHourKey, selected.hour);
      await prefs.setInt(_dailyReminderMinuteKey, selected.minute);
      if (mounted) {
        setState(() {
          _dailyReminderEnabled = true;
          _dailyReminderHour = selected.hour;
          _dailyReminderMinute = selected.minute;
        });
        _message('تم ضبط التنبيه اليومي محليًا');
      }
    } catch (_) {
      if (mounted) _message('تعذر إعداد الإشعار على هذا الجهاز أو المنصة.');
    }
  }

  Future<void> _setDailyHifzTarget(int? value) async {
    if (value == null) return;
    setState(() => _dailyHifzTarget = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_dailyHifzTargetKey, value);
  }

  Future<void> _toggleHiddenMemorizedVerses() async {
    setState(() => _hideMemorizedVerses = !_hideMemorizedVerses);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hideMemorizedKey, _hideMemorizedVerses);
  }

  Future<void> _toggleAllVerseText() async {
    setState(() => _hideAllVerseText = !_hideAllVerseText);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hideAllVerseTextKey, _hideAllVerseText);
  }

  Widget _memorizationCard(ColorScheme colors) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.school_outlined, color: AppColors.primary),
              SizedBox(width: 9),
              Text(
                'الحفظ والمراجعة',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'محفوظ ${_toArabic(_memorizedVerses.length)} من ٦٢٣٦ آية • للمراجعة ${_toArabic(_reviewVerses.length)}',
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: (_memorizedVerses.length / 6236).clamp(0.0, 1.0),
            color: AppColors.primary,
            backgroundColor: colors.surfaceContainerHighest,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Expanded(child: Text('هدف حفظ يومي')),
              DropdownButton<int>(
                value: _dailyHifzTarget,
                items: const [3, 5, 10, 20]
                    .map(
                      (count) => DropdownMenuItem(
                        value: count,
                        child: Text('${_toArabic(count)} آيات'),
                      ),
                    )
                    .toList(),
                onChanged: _setDailyHifzTarget,
              ),
            ],
          ),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _memorizedVerses.isEmpty
                  ? null
                  : _toggleHiddenMemorizedVerses,
              icon: Icon(
                _hideMemorizedVerses
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
              label: Text(
                _hideMemorizedVerses
                    ? 'إظهار آيات الحفظ'
                    : 'اختبر حفظك: أخفِ الآيات المحفوظة',
              ),
            ),
          ),
          const Text(
            'من قائمة أي آية يمكنك تسجيلها محفوظة أو إضافتها إلى المراجعة. التقدم محفوظ على هذا الجهاز.',
            style: TextStyle(fontSize: 12, height: 1.6),
          ),
        ],
      ),
    ),
  );

  Widget _khatmaCard(ColorScheme colors) {
    final todayDone = _completedWirdDays.contains(_todayKey);
    final hasPages = _catalog?.hasStructuredMetadata == true;
    final totalReadingUnits = hasPages ? 604 : 6236;
    final targetReadingUnits = (totalReadingUnits / _khatmaDays).ceil();
    final completedDays = _completedWirdDays
        .where(
          (day) =>
              day.compareTo(_khatmaStartDay) >= 0 &&
              day.compareTo(_todayKey) <= 0,
        )
        .length
        .clamp(0, _khatmaDays);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.calendar_month_rounded, color: AppColors.primary),
                SizedBox(width: 9),
                Text(
                  'ختمة وورد يومي',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Expanded(child: Text('خطة الختم')),
                DropdownButton<int>(
                  value: _khatmaDays,
                  items: const [7, 15, 30]
                      .map(
                        (days) => DropdownMenuItem(
                          value: days,
                          child: Text('$days يومًا'),
                        ),
                      )
                      .toList(),
                  onChanged: _setKhatmaDays,
                ),
              ],
            ),
            Text(
              hasPages
                  ? 'الورد التقريبي: ${_toArabic(targetReadingUnits)} صفحة يوميًا من أصل ٦٠٤ صفحات.'
                  : 'الورد التقريبي: ${_toArabic(targetReadingUnits)} آية يوميًا من أصل ٦٢٣٦ آية.',
              style: TextStyle(color: colors.onSurface.withValues(alpha: .7)),
            ),
            const SizedBox(height: 9),
            LinearProgressIndicator(
              value: completedDays / _khatmaDays,
              color: AppColors.primary,
              backgroundColor: colors.surfaceContainerHighest,
            ),
            const SizedBox(height: 7),
            Text(
              'أيام مكتملة: ${_toArabic(completedDays)} من ${_toArabic(_khatmaDays)}',
              style: TextStyle(
                fontSize: 12,
                color: colors.onSurface.withValues(alpha: .68),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _catalog == null ? null : _toggleWirdComplete,
                icon: Icon(
                  todayDone ? Icons.check_circle : Icons.check_circle_outline,
                ),
                label: Text(
                  todayDone ? 'أُلغي إكمال ورد اليوم' : 'تسجيل إكمال ورد اليوم',
                ),
              ),
            ),
            if (_catalog == null)
              const Text(
                'تعذّر تسجيل الورد الآن. أعد فتح المصحف وحاول مرة أخرى.',
                style: TextStyle(fontSize: 11),
              ),
          ],
        ),
      ),
    );
  }

  Widget _tools(ColorScheme colors) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      _khatmaCard(Theme.of(context).colorScheme),
      const SizedBox(height: 12),
      _memorizationCard(colors),
      const SizedBox(height: 12),
      _toolCard(
        Icons.search_rounded,
        'البحث في القرآن',
        'ابحث بكلمة أو بمرجع آية للوصول إلى موضعها في المصحف.',
        enabled: _catalog != null,
        onTap: _catalog == null
            ? null
            : () => setState(() => _section = _searchSection),
      ),
      _toolCard(
        Icons.menu_book_rounded,
        'التفسير',
        'اختر آية واقرأ تفسير السعدي لمعرفة معناها.',
        enabled: true,
        onTap: () => _openVerseActions(
          _catalog?.surah(_surah)?.verses.first ??
              const QuranVerse(surah: 1, number: 1, text: ''),
        ),
      ),
      _audioCard(colors),
      _translationInfoCard(colors),
      _dailyReminderCard(colors),
      _toolCard(
        Icons.note_alt_outlined,
        'الملاحظات',
        'اضغط علامة الآية في صفحة المصحف لإضافة مفضلة أو نسخ أو تدوين ملاحظة.',
        enabled: _catalog != null,
        onTap: _catalog == null
            ? null
            : () => setState(() => _section = _bookmarksSection),
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: .07),
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Text(
          '$kQuranAttributionText\n\nخط حفص العثماني: مجمع الملك فهد لطباعة المصحف الشريف.',
          style: TextStyle(height: 1.75),
        ),
      ),
    ],
  );

  Widget _audioCard(ColorScheme colors) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.headphones_rounded, color: AppColors.primary),
              SizedBox(width: 8),
              Text(
                'تلاوة السورة الحالية',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<int>(
            initialValue: _audioSurah,
            decoration: const InputDecoration(
              labelText: 'السورة',
              border: OutlineInputBorder(),
            ),
            items: List.generate(
              114,
              (index) => DropdownMenuItem(
                value: index + 1,
                child: Text(
                  '${_toArabic(index + 1)} • ${_surahName(index + 1)}',
                  style: const TextStyle(fontFamily: 'QuranUthmani'),
                ),
              ),
            ),
            onChanged: (surah) async {
              if (surah == null) return;
              await _changeAudioSurah(surah);
            },
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<int>(
            initialValue: _reciterIndex,
            decoration: const InputDecoration(
              labelText: 'القارئ',
              border: OutlineInputBorder(),
            ),
            items: [
              for (var i = 0; i < QuranReciter.verified.length; i++)
                DropdownMenuItem(
                  value: i,
                  child: Text(QuranReciter.verified[i].name),
                ),
            ],
            onChanged: (index) async {
              if (index == null) return;
              await _audioPlayer?.stop();
              if (mounted) {
                setState(() {
                  _reciterIndex = index;
                  _audioPlaying = false;
                  _audioHasSource = false;
                });
              }
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  'سورة ${_surahName(_audioSurah)} • تسجيل كامل',
                  style: TextStyle(
                    color: colors.onSurface.withValues(alpha: .75),
                  ),
                ),
              ),
              IconButton(
                onPressed: _audioSurah > 1
                    ? () async {
                        await _audioPlayer?.stop();
                        if (!mounted) return;
                        setState(() {
                          _audioSurah--;
                          _audioPlaying = false;
                          _audioHasSource = false;
                        });
                        await _playOrPauseSurah();
                      }
                    : null,
                icon: const Icon(Icons.skip_previous_rounded),
              ),
              FilledButton.tonalIcon(
                onPressed: _audioLoading ? null : _playOrPauseSurah,
                icon: _audioLoading
                    ? const SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        _audioPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
                label: Text(_audioPlaying ? 'إيقاف مؤقت' : 'تشغيل'),
              ),
              IconButton(
                onPressed: _audioSurah < 114
                    ? () async {
                        await _audioPlayer?.stop();
                        if (!mounted) return;
                        setState(() {
                          _audioSurah++;
                          _audioPlaying = false;
                          _audioHasSource = false;
                        });
                        await _playOrPauseSurah();
                      }
                    : null,
                icon: const Icon(Icons.skip_next_rounded),
              ),
            ],
          ),
          const Text(
            'تحتاج التلاوة إلى اتصال بالإنترنت، وتبدأ من أول السورة.',
            style: TextStyle(fontSize: 11, height: 1.6),
          ),
        ],
      ),
    ),
  );

  Widget _translationInfoCard(ColorScheme colors) => Card(
    child: ListTile(
      leading: CircleAvatar(
        backgroundColor: AppColors.primary.withValues(alpha: .1),
        child: const Icon(Icons.translate_rounded, color: AppColors.primary),
      ),
      title: const Text(
        'ترجمات معاني القرآن',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: const Text(
        'متاحة بالإنجليزية والفرنسية والتركية والإسبانية والألمانية. افتح قائمة أي آية لاختيار اللغة.',
      ),
      trailing: const Icon(
        Icons.check_circle_outline_rounded,
        color: AppColors.primary,
      ),
    ),
  );

  Widget _dailyReminderCard(ColorScheme colors) => Card(
    child: SwitchListTile.adaptive(
      secondary: const Icon(
        Icons.notifications_active_outlined,
        color: AppColors.primary,
      ),
      title: const Text(
        'تنبيه الورد اليومي',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        _dailyReminderEnabled
            ? 'يوميًا عند ${_dailyReminderHour.toString().padLeft(2, '0')}:${_dailyReminderMinute.toString().padLeft(2, '0')} • إشعار محلي على الجهاز'
            : 'اضبط تذكيرًا يوميًا محليًا على جهازك',
      ),
      value: _dailyReminderEnabled,
      onChanged: _selectAndScheduleWirdReminder,
      activeTrackColor: AppColors.primary,
    ),
  );

  Widget _toolCard(
    IconData icon,
    String title,
    String subtitle, {
    required bool enabled,
    VoidCallback? onTap,
  }) => Card(
    child: ListTile(
      leading: CircleAvatar(
        backgroundColor: AppColors.primary.withValues(alpha: .1),
        child: Icon(icon, color: AppColors.primary),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle),
      trailing: Icon(
        enabled ? Icons.arrow_forward_ios_rounded : Icons.lock_outline_rounded,
        size: 18,
      ),
      onTap: onTap,
    ),
  );

  Widget _emptyState(
    IconData icon,
    String title,
    String text,
    ColorScheme colors,
  ) => Center(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 160;
        return Padding(
          padding: EdgeInsets.all(compact ? 8 : 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: compact ? 24 : 42,
                color: AppColors.primary.withValues(alpha: .55),
              ),
              if (!compact) const SizedBox(height: 12),
              Text(
                title,
                maxLines: compact ? 1 : null,
                overflow: compact ? TextOverflow.ellipsis : null,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: compact ? 14 : 18,
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                ),
              ),
              if (!compact) ...[
                const SizedBox(height: 6),
                Text(
                  text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    height: 1.7,
                    color: colors.onSurface.withValues(alpha: .62),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    ),
  );

  Future<void> _chooseSurah() async {
    final options = List.generate(114, (index) {
      final number = index + 1;
      final surah = _catalog?.surah(number);
      return _QuranSurahChoice(
        number: number,
        displayNumber: _toArabic(number),
        name: surah?.name ?? _surahNames[index],
        englishName: surah?.englishName,
        transliteratedName: surah?.transliteratedName,
      );
    });
    final chosen = await showDialog<int>(
      context: context,
      builder: (_) => _QuranSurahPickerDialog(surahs: options),
    );
    if (chosen != null) await _setSurah(chosen);
  }

  Future<void> _chooseNumber(
    String label,
    int current,
    int max,
    ValueChanged<int> onChange,
  ) async {
    final chosen = await showDialog<int>(
      context: context,
      builder: (_) =>
          _QuranNumberDialog(label: label, current: current, max: max),
    );
    if (chosen != null) {
      onChange(chosen);
      if (label == 'صفحة') await _saveLocation();
    }
  }
}

class _QuranNumberDialog extends StatefulWidget {
  const _QuranNumberDialog({
    required this.label,
    required this.current,
    required this.max,
  });

  final String label;
  final int current;
  final int max;

  @override
  State<_QuranNumberDialog> createState() => _QuranNumberDialogState();
}

class _QuranNumberDialogState extends State<_QuranNumberDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.current.toString());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('الانتقال إلى ${widget.label}'),
    content: TextField(
      controller: _controller,
      keyboardType: TextInputType.number,
      autofocus: true,
      decoration: InputDecoration(hintText: 'من 1 إلى ${widget.max}'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('إلغاء'),
      ),
      FilledButton(
        onPressed: () {
          final value = int.tryParse(_controller.text);
          if (value != null && value >= 1 && value <= widget.max) {
            Navigator.pop(context, value);
          }
        },
        child: const Text('انتقال'),
      ),
    ],
  );
}

class _QuranNoteDialog extends StatefulWidget {
  const _QuranNoteDialog({required this.title, required this.initialValue});

  final String title;
  final String initialValue;

  @override
  State<_QuranNoteDialog> createState() => _QuranNoteDialogState();
}

class _QuranNoteDialogState extends State<_QuranNoteDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _controller,
      autofocus: true,
      maxLines: 4,
      decoration: const InputDecoration(hintText: 'اكتب ملاحظتك الشخصية'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('إلغاء'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _controller.text.trim()),
        child: const Text('حفظ'),
      ),
    ],
  );
}

class _QuranSurahChoice {
  const _QuranSurahChoice({
    required this.number,
    required this.displayNumber,
    required this.name,
    this.englishName,
    this.transliteratedName,
  });

  final int number;
  final String displayNumber;
  final String name;
  final String? englishName;
  final String? transliteratedName;
}

class _QuranSurahPickerDialog extends StatefulWidget {
  const _QuranSurahPickerDialog({required this.surahs});

  final List<_QuranSurahChoice> surahs;

  @override
  State<_QuranSurahPickerDialog> createState() =>
      _QuranSurahPickerDialogState();
}

class _QuranSurahPickerDialogState extends State<_QuranSurahPickerDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _controller.text.trim().toLowerCase();
    final items = widget.surahs.where((surah) {
      return surah.name.contains(_controller.text.trim()) ||
          (surah.englishName?.toLowerCase().contains(query) ?? false) ||
          (surah.transliteratedName?.toLowerCase().contains(query) ?? false);
    }).toList();

    return AlertDialog(
      title: const Text('الانتقال إلى سورة'),
      content: SizedBox(
        width: 420,
        height: 430,
        child: Column(
          children: [
            TextField(
              controller: _controller,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'اسم السورة بالعربية أو الإنجليزية',
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final surah = items[index];
                  return ListTile(
                    leading: Text(surah.displayNumber),
                    title: Text(
                      surah.name,
                      style: const TextStyle(fontFamily: 'QuranUthmani'),
                    ),
                    subtitle: surah.englishName == null
                        ? null
                        : Text(
                            '${surah.englishName}${surah.transliteratedName == null ? '' : ' (${surah.transliteratedName})'}',
                          ),
                    onTap: () => Navigator.pop(context, surah.number),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuranAyahRosettePainter extends CustomPainter {
  const _QuranAyahRosettePainter({required this.primary, required this.gold});

  final Color primary;
  final Color gold;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 1.5;
    final outline = Paint()
      ..color = primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = .85
      ..strokeJoin = StrokeJoin.round;
    final hairline = Paint()
      ..color = gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = .5;

    canvas.drawCircle(center, radius * .76, outline);
    canvas.drawCircle(center, radius * .61, hairline);

    // Delicate Ottoman crown above the round ayah seal.
    final crown = Path()
      ..moveTo(center.dx - radius * .48, center.dy - radius * .57)
      ..cubicTo(
        center.dx - radius * .49,
        center.dy - radius * 1.08,
        center.dx - radius * .18,
        center.dy - radius * 1.01,
        center.dx,
        center.dy - radius * .74,
      )
      ..cubicTo(
        center.dx + radius * .18,
        center.dy - radius * 1.01,
        center.dx + radius * .49,
        center.dy - radius * 1.08,
        center.dx + radius * .48,
        center.dy - radius * .57,
      );
    canvas.drawPath(crown, outline);
    canvas.drawCircle(
      Offset(center.dx, center.dy - radius * .91),
      radius * .075,
      Paint()..color = primary,
    );
    final baseLeaf = Path()
      ..moveTo(center.dx - radius * .34, center.dy + radius * .68)
      ..quadraticBezierTo(
        center.dx,
        center.dy + radius * 1.04,
        center.dx + radius * .34,
        center.dy + radius * .68,
      );
    canvas.drawPath(baseLeaf, hairline);
  }

  @override
  bool shouldRepaint(covariant _QuranAyahRosettePainter oldDelegate) =>
      oldDelegate.primary != primary || oldDelegate.gold != gold;
}

class _QuranOttomanSurahFramePainter extends CustomPainter {
  const _QuranOttomanSurahFramePainter({
    required this.primary,
    required this.gold,
    required this.paper,
  });

  final Color primary;
  final Color gold;
  final Color paper;

  Paint _line(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  Path _banner(Rect rect, double inset) {
    final r = rect.deflate(inset);
    final radius = math.min(5.0, r.height * .1);
    return Path()
      ..moveTo(r.left + radius, r.top)
      ..lineTo(r.right - radius, r.top)
      ..quadraticBezierTo(r.right, r.top, r.right, r.top + radius)
      ..lineTo(r.right, r.bottom - radius)
      ..quadraticBezierTo(r.right, r.bottom, r.right - radius, r.bottom)
      ..lineTo(r.left + radius, r.bottom)
      ..quadraticBezierTo(r.left, r.bottom, r.left, r.bottom - radius)
      ..lineTo(r.left, r.top + radius)
      ..quadraticBezierTo(r.left, r.top, r.left + radius, r.top)
      ..close();
  }

  Path _cartouche(Size size, double inset) {
    final left = size.width * .19 + inset;
    final right = size.width * .81 - inset;
    final top = 3 + inset;
    final bottom = size.height - 3 - inset;
    final middle = size.height / 2;
    final shoulder = math.min(9.0, (bottom - top) * .22);
    return Path()
      ..moveTo(left + shoulder, top)
      ..lineTo(right - shoulder, top)
      ..cubicTo(
        right - shoulder * .1,
        top,
        right - shoulder * .05,
        middle - 9,
        right,
        middle - 6,
      )
      ..quadraticBezierTo(right + 4, middle, right, middle + 6)
      ..cubicTo(
        right - shoulder * .05,
        middle + 9,
        right - shoulder * .1,
        bottom,
        right - shoulder,
        bottom,
      )
      ..lineTo(left + shoulder, bottom)
      ..cubicTo(
        left + shoulder * .1,
        bottom,
        left + shoulder * .05,
        middle + 9,
        left,
        middle + 6,
      )
      ..quadraticBezierTo(left - 4, middle, left, middle - 6)
      ..cubicTo(
        left + shoulder * .05,
        middle - 9,
        left + shoulder * .1,
        top,
        left + shoulder,
        top,
      )
      ..close();
  }

  void _flower(Canvas canvas, Offset center, double radius) {
    final petalPaint = _line(primary, .85);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    for (var i = 0; i < 8; i++) {
      canvas.save();
      canvas.rotate(i * math.pi / 4);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(0, -radius * .48),
          width: radius * .43,
          height: radius * .78,
        ),
        petalPaint,
      );
      canvas.restore();
    }
    canvas.drawCircle(Offset.zero, radius * .29, _line(gold, .55));
    canvas.drawCircle(Offset.zero, radius * .13, Paint()..color = primary);
    canvas.restore();
  }

  void _sideOrnament(Canvas canvas, Size size, bool leftSide) {
    final direction = leftSide ? 1.0 : -1.0;
    final center = Offset(
      leftSide ? size.width * .115 : size.width * .885,
      size.height / 2,
    );
    final radius = math.min(13.0, size.height * .23);
    final ink = _line(primary, .78);
    final fine = _line(gold, .48);
    _flower(canvas, center, radius);

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(direction, 1);
    final vines = Path()
      ..moveTo(radius * .85, 0)
      ..cubicTo(
        radius * 1.25,
        -radius * .55,
        radius * 1.6,
        -radius * .95,
        radius * 2,
        -radius * .75,
      )
      ..cubicTo(
        radius * 2.45,
        -radius * .5,
        radius * 2.2,
        0,
        radius * 1.85,
        -radius * .12,
      )
      ..cubicTo(
        radius * 1.55,
        -radius * .25,
        radius * 1.68,
        -radius * .58,
        radius * 1.92,
        -radius * .52,
      )
      ..moveTo(radius * .85, 0)
      ..cubicTo(
        radius * 1.25,
        radius * .55,
        radius * 1.6,
        radius * .95,
        radius * 2,
        radius * .75,
      )
      ..cubicTo(
        radius * 2.45,
        radius * .5,
        radius * 2.2,
        0,
        radius * 1.85,
        radius * .12,
      )
      ..cubicTo(
        radius * 1.55,
        radius * .25,
        radius * 1.68,
        radius * .58,
        radius * 1.92,
        radius * .52,
      )
      ..moveTo(-radius * .85, 0)
      ..cubicTo(
        -radius * 1.45,
        -radius * .3,
        -radius * 2.15,
        -radius * .95,
        -radius * 2.45,
        -radius * .65,
      )
      ..cubicTo(
        -radius * 2.75,
        -radius * .35,
        -radius * 2.35,
        0,
        -radius * 2.05,
        -radius * .2,
      )
      ..moveTo(-radius * .85, 0)
      ..cubicTo(
        -radius * 1.45,
        radius * .3,
        -radius * 2.15,
        radius * .95,
        -radius * 2.45,
        radius * .65,
      )
      ..cubicTo(
        -radius * 2.75,
        radius * .35,
        -radius * 2.35,
        0,
        -radius * 2.05,
        radius * .2,
      );
    canvas.drawPath(vines, ink);

    final leaves = Path()
      ..moveTo(-radius * .35, -radius * .8)
      ..cubicTo(
        -radius * .45,
        -radius * 1.65,
        radius * .15,
        -radius * 1.85,
        radius * .5,
        -radius * 1.35,
      )
      ..cubicTo(
        radius * .62,
        -radius * 1.05,
        radius * .14,
        -radius * .9,
        -radius * .35,
        -radius * .8,
      )
      ..moveTo(-radius * .35, radius * .8)
      ..cubicTo(
        -radius * .45,
        radius * 1.65,
        radius * .15,
        radius * 1.85,
        radius * .5,
        radius * 1.35,
      )
      ..cubicTo(
        radius * .62,
        radius * 1.05,
        radius * .14,
        radius * .9,
        -radius * .35,
        radius * .8,
      )
      ..moveTo(-radius * 1.55, -radius * .08)
      ..cubicTo(
        -radius * 1.15,
        -radius * .7,
        -radius * .75,
        -radius * .72,
        -radius * .8,
        -radius * .12,
      )
      ..moveTo(-radius * 1.55, radius * .08)
      ..cubicTo(
        -radius * 1.15,
        radius * .7,
        -radius * .75,
        radius * .72,
        -radius * .8,
        radius * .12,
      );
    canvas.drawPath(leaves, ink);
    canvas.drawLine(
      Offset(radius * 1.7, -radius * .17),
      Offset(radius * 2.25, -radius * .17),
      fine,
    );
    canvas.drawLine(
      Offset(radius * 1.7, radius * .17),
      Offset(radius * 2.25, radius * .17),
      fine,
    );
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawPath(_banner(bounds, 1.5), Paint()..color = paper);
    canvas.drawPath(_banner(bounds, 1.5), _line(primary, 1.1));
    canvas.drawPath(_banner(bounds, 4.2), _line(gold, .62));

    _sideOrnament(canvas, size, true);
    _sideOrnament(canvas, size, false);

    final plaque = _cartouche(size, 1.5);
    canvas.drawPath(plaque, Paint()..color = paper);
    canvas.drawPath(plaque, _line(primary, 1.05));
    canvas.drawPath(_cartouche(size, 4), _line(gold, .55));
  }

  @override
  bool shouldRepaint(covariant _QuranOttomanSurahFramePainter oldDelegate) =>
      oldDelegate.primary != primary ||
      oldDelegate.gold != gold ||
      oldDelegate.paper != paper;
}
