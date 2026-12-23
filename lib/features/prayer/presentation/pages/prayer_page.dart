import 'package:mujahid/shared/navigation/app_back_navigation.dart';
import 'dart:async';

import 'package:adhan_dart/adhan_dart.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../domain/entities/next_prayer.dart';
import '../../data/prayer_notification_service.dart';
import '../../data/prayer_reminder_settings.dart';
import '../../data/cached_qibla_location.dart';
import '../../data/prayer_commitment_sync.dart';
import '../../data/prayer_tracker.dart';
import '../widgets/next_prayer_card.dart';
import '../../../../shared/widgets/mujahid_bottom_navigation_bar.dart';

class _Governorate {
  const _Governorate(this.name, this.lat, this.lon);
  final String name;
  final double lat;
  final double lon;
}

const _governorates = <_Governorate>[
  _Governorate('القاهرة', 30.0444, 31.2357),
  _Governorate('الجيزة', 30.0131, 31.2089),
  _Governorate('الإسكندرية', 31.2001, 29.9187),
  _Governorate('القليوبية', 30.3292, 31.2165),
  _Governorate('الدقهلية', 31.0364, 31.3807),
  _Governorate('الشرقية', 30.7327, 31.7195),
  _Governorate('الغربية', 30.8754, 31.0335),
  _Governorate('المنوفية', 30.5972, 30.9876),
  _Governorate('البحيرة', 30.8481, 30.3436),
  _Governorate('كفر الشيخ', 31.1107, 30.9388),
  _Governorate('دمياط', 31.4175, 31.8144),
  _Governorate('بورسعيد', 31.2653, 32.3019),
  _Governorate('الإسماعيلية', 30.5965, 32.2715),
  _Governorate('السويس', 29.9668, 32.5498),
  _Governorate('الفيوم', 29.3084, 30.8428),
  _Governorate('بني سويف', 29.0661, 31.0994),
  _Governorate('المنيا', 28.1099, 30.7503),
  _Governorate('أسيوط', 27.1809, 31.1837),
  _Governorate('سوهاج', 26.5591, 31.6957),
  _Governorate('قنا', 26.1551, 32.716),
  _Governorate('الأقصر', 25.6872, 32.6396),
  _Governorate('أسوان', 24.0889, 32.8998),
  _Governorate('البحر الأحمر', 27.2579, 33.8116),
  _Governorate('الوادي الجديد', 25.439, 30.5586),
  _Governorate('مطروح', 31.3543, 27.2373),
  _Governorate('شمال سيناء', 31.1321, 33.8033),
  _Governorate('جنوب سيناء', 28.4901, 34.5155),
];

class _AdhanVoice {
  const _AdhanVoice(this.id, this.name, this.source, {this.offline = false});
  final String id;
  final String name;
  final String source;
  final bool offline;
}

const _adhanVoices = <_AdhanVoice>[
  _AdhanVoice(
    'abdulbasit',
    'عبدالباسط عبدالصمد',
    'audio/adhan/voices/abdulbasit.mp3',
    offline: true,
  ),
  _AdhanVoice(
    'abdulbasit_2',
    'عبدالباسط عبدالصمد · تسجيل ٢',
    'audio/adhan/voices/abdulbasit_2.mp3',
    offline: true,
  ),
  _AdhanVoice(
    'mishary',
    'مشاري العفاسي',
    'audio/adhan/voices/mishary.mp3',
    offline: true,
  ),
  _AdhanVoice(
    'nasser',
    'ناصر القطامي',
    'audio/adhan/voices/nasser.mp3',
    offline: true,
  ),
  _AdhanVoice(
    'minshawi',
    'محمد صديق المنشاوي',
    'audio/adhan/voices/minshawi.mp3',
    offline: true,
  ),
  _AdhanVoice(
    'hussary',
    'محمود خليل الحصري · أذان القاهرة، مصر',
    'audio/adhan/voices/hussary.mp3',
    offline: true,
  ),
  _AdhanVoice(
    'refaat',
    'محمد رفعت · أذان القاهرة، مصر',
    'audio/adhan/voices/refaat.mp3',
    offline: true,
  ),
  _AdhanVoice(
    'naqshabandi',
    'سيد النقشبندي',
    'audio/adhan/voices/naqshabandi.mp3',
    offline: true,
  ),
  _AdhanVoice(
    'muhammad_ramadan',
    'محمد رمضان سعد · أذان الحرم المكي السعودي',
    'audio/adhan/voices/muhammad_ramadan.mp3',
    offline: true,
  ),
  _AdhanVoice(
    'haram_makki_saudi',
    'أذان الحرم المكي السعودي',
    'audio/adhan/voices/haram_makki_saudi.mp3',
    offline: true,
  ),
];

const _names = ['الفجر', 'الشروق', 'الظهر', 'العصر', 'المغرب', 'العشاء'];

class PrayerPage extends StatefulWidget {
  const PrayerPage({super.key});

  @override
  State<PrayerPage> createState() => _PrayerPageState();
}

class _PrayerPageState extends State<PrayerPage> {
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  _Governorate _city = _governorates.first;
  double? _latitude;
  double? _longitude;
  bool _locating = true;
  bool _locationDetected = false;
  String? _locationMessage;
  String _adhanVoiceId = 'naqshabandi';
  List<bool> _prayerNotifications = List<bool>.filled(5, false);
  List<String> _muadhdhinByPrayer = List<String>.filled(5, 'naqshabandi');
  int _adhanVolumePercent = 100;
  final AudioPlayer _previewPlayer = AudioPlayer();
  String? _previewVoiceId;
  bool _previewPlaying = false;
  List<bool> _prayersChecked = List<bool>.filled(5, false);
  Timer? _minuteTicker;

  @override
  void initState() {
    super.initState();
    _initializeLocation();
    _previewPlayer.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _previewVoiceId = null;
          _previewPlaying = false;
        });
      }
    });
    _minuteTicker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _initializeLocation() async {
    final reminderSettings = await PrayerReminderSettings.load();
    if (!mounted) return;
    setState(() {
      _prayerNotifications = reminderSettings.enabledPrayers;
      _adhanVolumePercent = reminderSettings.volumePercent;
      _adhanVoiceId = reminderSettings.defaultMuadhdhinId == 'attached'
          ? 'naqshabandi'
          : reminderSettings.defaultMuadhdhinId;
      _muadhdhinByPrayer = reminderSettings.muadhdhinIdsByPrayer
          .map((id) => id == 'attached' ? 'naqshabandi' : id)
          .toList(growable: false);
    });
    await _detectLocation();
    await _loadPrayerChecks();
  }

  Future<void> _loadPrayerChecks() async {
    final requestedDate = _date;
    final checked = await PrayerTracker.loadDay(requestedDate);
    if (!mounted || !DateUtils.isSameDay(_date, requestedDate)) return;
    setState(() => _prayersChecked = List<bool>.generate(5, checked.contains));
  }

  Future<void> _togglePrayerCheck(int prayerIndex) async {
    final requestedDate = _date;
    final updated = List<bool>.of(_prayersChecked);
    updated[prayerIndex] = !updated[prayerIndex];
    setState(() => _prayersChecked = updated);
    await PrayerTracker.setChecked(
      requestedDate,
      prayerIndex,
      updated[prayerIndex],
    );
    // Only today's log is relevant to an active Journey/Challenge, and
    // merely viewing (or flipping through) dates must never write to them.
    if (!DateUtils.isSameDay(requestedDate, DateTime.now())) return;
    try {
      await PrayerCommitmentSync.sync(day: requestedDate, prayers: updated);
    } catch (error) {
      debugPrint('Prayer commitment sync skipped: $error');
    }
  }

  Future<void> _detectLocation({bool openSettingsIfNeeded = false}) async {
    if (mounted) setState(() => _locating = true);
    try {
      final cached = await CachedQiblaLocation.load();
      if (cached != null && cached.isRecent() && mounted) {
        setState(() {
          _latitude = cached.latitude;
          _longitude = cached.longitude;
          _city = _nearestGovernorate(cached.latitude, cached.longitude);
          _locationDetected = true;
          _locating = false;
          _locationMessage = 'تم استخدام آخر موقع محفوظ؛ جارٍ التحديث';
        });
      }

      if (!await Geolocator.isLocationServiceEnabled()) {
        if (openSettingsIfNeeded) await Geolocator.openLocationSettings();
        throw const _PrayerLocationException('خدمة الموقع مغلقة');
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (permission == LocationPermission.deniedForever &&
            openSettingsIfNeeded) {
          await Geolocator.openAppSettings();
        }
        throw const _PrayerLocationException('إذن الموقع غير متاح');
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 6),
        ),
      );
      final nearestCity = _nearestGovernorate(
        position.latitude,
        position.longitude,
      );
      if (!mounted) return;
      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
        _city = nearestCity;
        _locationDetected = true;
        _locating = false;
        _locationMessage = null;
      });
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('prayer_governorate', nearestCity.name);
      await CachedQiblaLocation.save(
        latitude: position.latitude,
        longitude: position.longitude,
        updatedAt: position.timestamp,
      );
      await _schedulePrayerReminders();
    } on _PrayerLocationException catch (error) {
      if (mounted) {
        setState(() {
          _locating = false;
          _locationMessage = _locationDetected
              ? 'آخر موقع محفوظ؛ ${error.message}'
              : error.message;
        });
      }
      await _schedulePrayerReminders();
    } on TimeoutException {
      if (mounted) {
        setState(() {
          _locating = false;
          _locationMessage = _locationDetected
              ? 'آخر موقع محفوظ؛ GPS لم يستجب في الوقت المحدد'
              : 'GPS لم يحدد موقعك؛ فعّلي الموقع وحاولي مرة أخرى';
        });
      }
      await _schedulePrayerReminders();
    } on PermissionDeniedException {
      if (mounted) {
        setState(() {
          _locating = false;
          _locationMessage = _locationDetected
              ? 'آخر موقع محفوظ؛ اسمحي بإذن الموقع لتحديثه'
              : 'اسمحي بإذن الموقع من إعدادات التطبيق';
        });
      }
      await _schedulePrayerReminders();
    } on LocationServiceDisabledException {
      if (mounted) {
        setState(() {
          _locating = false;
          _locationMessage = _locationDetected
              ? 'آخر موقع محفوظ؛ خدمة GPS مغلقة'
              : 'خدمة GPS مغلقة؛ اضغطي لفتح إعدادات الموقع';
        });
      }
      await _schedulePrayerReminders();
    } on PermissionDefinitionsNotFoundException {
      if (mounted) {
        setState(() {
          _locating = false;
          _locationMessage = 'إعداد إذن الموقع ناقص في التطبيق';
        });
      }
      await _schedulePrayerReminders();
    } on PermissionRequestInProgressException {
      if (mounted) {
        setState(() {
          _locating = false;
          _locationMessage = 'جارٍ طلب إذن الموقع؛ حاولي بعد لحظة';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _locating = false;
          _locationMessage = _locationDetected
              ? 'آخر موقع محفوظ؛ تعذر تحديثه الآن'
              : 'تعذر تحديد موقعك (${error.runtimeType})؛ راجعي إذن الموقع وGPS';
        });
      }
      await _schedulePrayerReminders();
    }
  }

  Future<void> _selectCity() async {
    final searchController = TextEditingController();
    _Governorate? selectedCity;
    try {
      selectedCity = await showDialog<_Governorate>(
        context: context,
        barrierDismissible: true,
        builder: (dialogContext) {
          var query = '';
          var selected = _city;
          final dark = Theme.of(dialogContext).brightness == Brightness.dark;
          final surface = dark
              ? AppColors.darkBackground
              : AppColors.lightBackground;
          return StatefulBuilder(
            builder: (context, setDialogState) {
              final filtered = _governorates
                  .where((city) => city.name.contains(query.trim()))
                  .toList(growable: false);
              final availableHeight =
                  MediaQuery.sizeOf(context).height -
                  MediaQuery.viewInsetsOf(context).bottom;
              return Dialog(
                insetPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 18,
                ),
                backgroundColor: Colors.transparent,
                elevation: 10,
                child: Container(
                  height: availableHeight * .88,
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(36),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      SizedBox(
                        height: 178,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.asset(
                              'assets/images/features/prayer/prayer_header.jpg',
                              fit: BoxFit.cover,
                            ),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: dark
                                      ? [
                                          AppColors.primary.withValues(
                                            alpha: .2,
                                          ),
                                          AppColors.darkBackground.withValues(
                                            alpha: .9,
                                          ),
                                        ]
                                      : [
                                          Colors.white.withValues(alpha: .05),
                                          Colors.white.withValues(alpha: .95),
                                        ],
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                20,
                                20,
                                14,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Container(
                                    width: 54,
                                    height: 54,
                                    decoration: BoxDecoration(
                                      color: AppColors.primary,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: AppColors.gold,
                                        width: 2,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.location_on_rounded,
                                      color: AppColors.gold,
                                      size: 31,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    'تحديد المحافظة',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(
                                          fontWeight: FontWeight.w900,
                                          color: dark
                                              ? Colors.white
                                              : AppColors.primary,
                                        ),
                                  ),
                                  Text(
                                    'حدد المحافظة لعرض المواقيت بدقة',
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: dark
                                              ? Colors.white
                                              : AppColors.darkText,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        child: TextField(
                          controller: searchController,
                          textDirection: TextDirection.rtl,
                          decoration: InputDecoration(
                            hintText: 'البحث عن المحافظة...',
                            prefixIcon: const Icon(Icons.search_rounded),
                            filled: true,
                            fillColor: dark
                                ? AppColors.cardTeal
                                : const Color(0xFFFFFCF8),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(28),
                            ),
                          ),
                          onChanged: (value) =>
                              setDialogState(() => query = value),
                        ),
                      ),
                      Expanded(
                        child: filtered.isEmpty
                            ? const Center(
                                child: Text('لا توجد محافظة بهذا الاسم'),
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  4,
                                  16,
                                  8,
                                ),
                                itemCount: filtered.length,
                                itemBuilder: (context, index) {
                                  final city = filtered[index];
                                  final isSelected = selected.name == city.name;
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 7),
                                    child: Material(
                                      color: isSelected
                                          ? AppColors.primary
                                          : (dark
                                                ? AppColors.cardTeal
                                                : const Color(0xFFFFFCF8)),
                                      borderRadius: BorderRadius.circular(22),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(22),
                                        onTap: () => setDialogState(
                                          () => selected = city,
                                        ),
                                        child: Container(
                                          height: 56,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                          ),
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              22,
                                            ),
                                            border: Border.all(
                                              color: isSelected
                                                  ? AppColors.gold
                                                  : (dark
                                                        ? AppColors.darkBorder
                                                        : AppColors.border),
                                            ),
                                          ),
                                          child: Directionality(
                                            textDirection: TextDirection.rtl,
                                            child: Row(
                                              children: [
                                                Text(
                                                  city.name,
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    color: isSelected
                                                        ? Colors.white
                                                        : null,
                                                  ),
                                                ),
                                                const Spacer(),
                                                Icon(
                                                  isSelected
                                                      ? Icons
                                                            .check_circle_rounded
                                                      : Icons
                                                            .radio_button_unchecked_rounded,
                                                  color: isSelected
                                                      ? AppColors.gold
                                                      : (dark
                                                            ? AppColors
                                                                  .secondaryText
                                                            : AppColors
                                                                  .darkText),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                        child: Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(54),
                                  shape: const StadiumBorder(),
                                ),
                                onPressed: () => Navigator.pop(context),
                                icon: const Icon(Icons.close_rounded),
                                label: const Text('إلغاء'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size.fromHeight(54),
                                  shape: const StadiumBorder(),
                                ),
                                onPressed: () =>
                                    Navigator.pop(context, selected),
                                icon: const Icon(Icons.check_rounded),
                                label: const Text('تأكيد الاختيار'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    } finally {
      searchController.dispose();
    }

    final city = selectedCity;
    if (city == null || !mounted) return;
    setState(() {
      _city = city;
      _latitude = city.lat;
      _longitude = city.lon;
      _locationDetected = false;
      _locating = false;
      _locationMessage = 'تم اختيار المحافظة يدويًا';
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('prayer_governorate', city.name);
    await CachedQiblaLocation.save(
      latitude: city.lat,
      longitude: city.lon,
      updatedAt: DateTime.now(),
    );
    await _schedulePrayerReminders();
  }

  _Governorate _nearestGovernorate(double latitude, double longitude) {
    var nearest = _governorates.first;
    var nearestDistance = double.infinity;
    for (final governorate in _governorates) {
      final distance = Geolocator.distanceBetween(
        latitude,
        longitude,
        governorate.lat,
        governorate.lon,
      );
      if (distance < nearestDistance) {
        nearest = governorate;
        nearestDistance = distance;
      }
    }
    return nearest;
  }

  PrayerTimes _times(DateTime date) {
    final coordinates = Coordinates(
      _latitude ?? _city.lat,
      _longitude ?? _city.lon,
    );
    final params = CalculationMethodParameters.egyptian()
      ..madhab = Madhab.shafi;
    return PrayerTimes(
      coordinates: coordinates,
      date: date,
      calculationParameters: params,
    );
  }

  List<DateTime> _asList(DateTime date) {
    final times = _times(date);
    return [
      times.fajr.toLocal(),
      times.sunrise.toLocal(),
      times.dhuhr.toLocal(),
      times.asr.toLocal(),
      times.maghrib.toLocal(),
      times.isha.toLocal(),
    ];
  }

  void _changeDate(DateTime date) {
    setState(() => _date = DateUtils.dateOnly(date));
    _loadPrayerChecks();
  }

  Future<void> _togglePrayerReminder(int prayerIndex, bool enabled) async {
    if (enabled) {
      final granted = await PrayerNotificationService.requestPermissions();
      if (!granted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('اسمحي بالإشعارات لتفعيل تذكير الصلاة'),
            ),
          );
        }
        return;
      }
    }
    final updated = List<bool>.of(_prayerNotifications)
      ..[prayerIndex] = enabled;
    if (!mounted) return;
    setState(() {
      _prayerNotifications = updated;
    });
    await _saveReminderSettings();
    await _schedulePrayerReminders();
  }

  Future<void> _toggleAllPrayerReminders() async {
    final enable = !_prayerNotifications.every((value) => value);
    if (enable) {
      final granted = await PrayerNotificationService.requestPermissions();
      if (!granted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('اسمحي بالإشعارات لتفعيل الأذان')),
          );
        }
        return;
      }
    }
    if (!mounted) return;
    setState(() => _prayerNotifications = List<bool>.filled(5, enable));
    await _saveReminderSettings();
    await _schedulePrayerReminders();
  }

  Future<void> _saveReminderSettings({
    int? volumePercent,
    String? defaultMuadhdhinId,
    List<String>? muadhdhinIdsByPrayer,
  }) async {
    final settings = PrayerReminderSettings(
      enabledPrayers: _prayerNotifications,
      volumePercent: volumePercent ?? _adhanVolumePercent,
      defaultMuadhdhinId: defaultMuadhdhinId ?? _adhanVoiceId,
      muadhdhinIdsByPrayer: muadhdhinIdsByPrayer ?? _muadhdhinByPrayer,
    );
    await settings.save();
  }

  Future<void> _schedulePrayerReminders() async {
    final firstDay = DateUtils.dateOnly(DateTime.now());
    final days = List.generate(
      30,
      (index) => _asList(firstDay.add(Duration(days: index))),
    );
    await PrayerNotificationService.schedulePrayerReminders(
      prayerTimesByDay: days,
      enabledPrayers: _prayerNotifications,
      volumePercent: _adhanVolumePercent,
      muadhdhinIdsByPrayer: _muadhdhinByPrayer,
    );
  }

  Future<void> _chooseAdhanVoice([int? prayerIndex]) async {
    var selection = prayerIndex == null
        ? _adhanVoiceId
        : _muadhdhinByPrayer[prayerIndex];
    var volume = _adhanVolumePercent.toDouble();
    var query = '';
    final selected = await showModalBottomSheet<(String, int)>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final theme = Theme.of(sheetContext);
          final dark = theme.brightness == Brightness.dark;
          final voices = _adhanVoices
              .where((voice) => voice.name.contains(query.trim()))
              .toList(growable: false);
          return SafeArea(
            child: Container(
              height: MediaQuery.sizeOf(context).height * .88,
              decoration: BoxDecoration(
                color: dark
                    ? AppColors.darkBackground
                    : AppColors.lightBackground,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(30),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(16, 22, 16, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 116,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            'assets/images/features/prayer/prayer_header.jpg',
                            fit: BoxFit.cover,
                            cacheWidth: 480,
                          ),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  AppColors.primary.withValues(alpha: .20),
                                  (dark
                                          ? AppColors.darkBackground
                                          : AppColors.lightBackground)
                                      .withValues(alpha: .96),
                                ],
                              ),
                            ),
                          ),
                          const Align(
                            alignment: Alignment.topCenter,
                            child: Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: Icon(
                                Icons.graphic_eq_rounded,
                                color: AppColors.gold,
                                size: 30,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'اختيار صوت الأذان',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'اختيار المؤذن للاستماع إلى الأذان',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    textDirection: TextDirection.rtl,
                    decoration: InputDecoration(
                      hintText: 'البحث عن مؤذن...',
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: AppColors.primary,
                      ),
                      filled: true,
                      fillColor: dark ? AppColors.cardTeal : AppColors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(26),
                        borderSide: BorderSide(
                          color: dark ? AppColors.darkBorder : AppColors.border,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(26),
                        borderSide: BorderSide(
                          color: dark ? AppColors.darkBorder : AppColors.border,
                        ),
                      ),
                    ),
                    onChanged: (value) => setSheetState(() => query = value),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView.builder(
                      itemCount: voices.length,
                      itemBuilder: (context, index) {
                        final voice = voices[index];
                        final chosen = selection == voice.id;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Material(
                            color: chosen
                                ? AppColors.primary
                                : (dark ? AppColors.cardTeal : AppColors.white),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                              side: BorderSide(
                                color: chosen
                                    ? AppColors.gold
                                    : (dark
                                          ? AppColors.darkBorder
                                          : AppColors.border),
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: chosen
                                        ? AppColors.gold
                                        : (dark
                                              ? AppColors.darkBackground
                                              : AppColors.softSurface),
                                    child: const Icon(
                                      Icons.graphic_eq_rounded,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  title: Text(
                                    voice.name,
                                    style: TextStyle(
                                      color: chosen ? Colors.white : null,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip:
                                            _previewPlaying &&
                                                _previewVoiceId == voice.id
                                            ? 'إيقاف المعاينة'
                                            : 'تشغيل المعاينة',
                                        onPressed: () async {
                                          await _previewAdhan(
                                            volumePercent: volume.round(),
                                            voiceId: voice.id,
                                          );
                                          if (context.mounted) {
                                            setSheetState(() {});
                                          }
                                        },
                                        icon: Icon(
                                          _previewPlaying &&
                                                  _previewVoiceId == voice.id
                                              ? Icons.stop_circle_rounded
                                              : Icons
                                                    .play_circle_outline_rounded,
                                        ),
                                        color: chosen
                                            ? AppColors.gold
                                            : AppColors.primary,
                                      ),
                                      Icon(
                                        chosen
                                            ? Icons.check_circle_rounded
                                            : Icons
                                                  .radio_button_unchecked_rounded,
                                        color: chosen
                                            ? AppColors.gold
                                            : (dark
                                                  ? AppColors.secondaryText
                                                  : AppColors.secondaryText),
                                      ),
                                    ],
                                  ),
                                  onTap: () =>
                                      setSheetState(() => selection = voice.id),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Row(
                    children: [
                      const Icon(
                        Icons.volume_down_rounded,
                        color: AppColors.primary,
                      ),
                      Expanded(
                        child: Slider(
                          min: 0,
                          max: 100,
                          divisions: 100,
                          value: volume,
                          label: '${volume.round()}%',
                          activeColor: AppColors.primary,
                          onChanged: (value) =>
                              setSheetState(() => volume = value),
                        ),
                      ),
                      SizedBox(
                        width: 44,
                        child: Text(
                          '${volume.round()}%',
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          child: const Text('إلغاء'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => Navigator.pop(sheetContext, (
                            selection,
                            volume.round().clamp(0, 100),
                          )),
                          icon: const Icon(Icons.check),
                          label: const Text('تطبيق'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    await _stopAdhanPreview();
    if (selected == null || !mounted) return;
    final selectedVoice = selected.$1;
    final selectedVolume = selected.$2;
    if (prayerIndex == null) {
      final updated = List<String>.of(_muadhdhinByPrayer)
        ..setAll(
          0,
          _muadhdhinByPrayer.map(
            (voiceId) => voiceId == _adhanVoiceId ? selectedVoice : voiceId,
          ),
        );
      setState(() {
        _adhanVoiceId = selectedVoice;
        _muadhdhinByPrayer = updated;
        _adhanVolumePercent = selectedVolume;
      });
    } else {
      final updated = List<String>.of(_muadhdhinByPrayer)
        ..[prayerIndex] = selectedVoice;
      setState(() {
        _muadhdhinByPrayer = updated;
        _adhanVolumePercent = selectedVolume;
      });
    }
    await _saveReminderSettings(
      defaultMuadhdhinId: prayerIndex == null ? selectedVoice : null,
      muadhdhinIdsByPrayer: _muadhdhinByPrayer,
    );
    await _schedulePrayerReminders();
  }

  Future<void> _stopAdhanPreview() async {
    if (_previewVoiceId == null) return;
    await _previewPlayer.stop();
    if (mounted) {
      setState(() {
        _previewVoiceId = null;
        _previewPlaying = false;
      });
    }
  }

  Future<void> _previewAdhan({int? volumePercent, String? voiceId}) async {
    final id = voiceId ?? _adhanVoiceId;
    if (_previewVoiceId == id) {
      await _stopAdhanPreview();
      return;
    }
    try {
      await _previewPlayer.stop();
      if (mounted) {
        setState(() {
          _previewVoiceId = null;
          _previewPlaying = false;
        });
      }
      final voice = _adhanVoices.firstWhere((item) => item.id == id);
      await _previewPlayer.setAudioContext(
        AudioContextConfig(route: AudioContextConfigRoute.speaker).build(),
      );
      await _previewPlayer.setVolume(
        (volumePercent ?? _adhanVolumePercent) / 100,
      );
      await _previewPlayer.play(AssetSource(voice.source));
      if (mounted) {
        setState(() {
          _previewVoiceId = id;
          _previewPlaying = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _previewVoiceId = null;
          _previewPlaying = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر تشغيل معاينة الأذان')),
        );
      }
    }
  }

  String get _selectedAdhanVoice => _adhanVoices
      .firstWhere(
        (voice) => voice.id == _adhanVoiceId,
        orElse: () => _adhanVoices.first,
      )
      .name;

  String _dateLabel(DateTime date) {
    const days = [
      'الاثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    const months = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    return '${days[date.weekday - 1]}، ${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _time(DateTime value) {
    final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
    final minute = value.minute.toString().padLeft(2, '0');
    return '$hour:$minute ${value.hour < 12 ? 'ص' : 'م'}';
  }

  @override
  void dispose() {
    _minuteTicker?.cancel();
    unawaited(_previewPlayer.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).copyWith(
      textTheme: Theme.of(
        context,
      ).textTheme.apply(fontFamily: 'IBMPlexSansArabic'),
      colorScheme: Theme.of(context).colorScheme.copyWith(
        onSurface: Theme.of(context).brightness == Brightness.dark
            ? AppColors.white
            : AppColors.darkText,
        onSurfaceVariant: Theme.of(context).brightness == Brightness.dark
            ? AppColors.white
            : AppColors.secondaryText,
      ),
    );
    final dark = theme.brightness == Brightness.dark;
    final times = _asList(_date);
    final now = DateTime.now();
    final todayTimes = _asList(now);
    final nextPrayer = NextPrayer.find(
      todayTimes: todayTimes,
      tomorrowTimes: _asList(now.add(const Duration(days: 1))),
      now: now,
    );
    var nextIndex = todayTimes.indexWhere((time) => time.isAfter(now));
    if (nextIndex == 1) nextIndex++;
    if (nextIndex < 0) nextIndex = 0;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      bottomNavigationBar: MujahidBottomNavigationBar(
        currentDestination: null,
        onDestinationSelected: (destination) {
          final route = switch (destination) {
            MujahidDestination.home => AppRoutes.home,
            MujahidDestination.settings => AppRoutes.settings,
            MujahidDestination.prayer => AppRoutes.prayer,
            MujahidDestination.prayerCompanions => AppRoutes.fajrCompanions,
            MujahidDestination.ai => AppRoutes.aiAssistant,
            MujahidDestination.quran => AppRoutes.quran,
          };
          appNavigate(context, route);
        },
      ),
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: const ClampingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _header(context, dark)),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              sliver: SliverList.list(
                children: [
                  if (nextPrayer != null) ...[
                    NextPrayerCard(
                      key: ValueKey(nextPrayer.time),
                      prayer: nextPrayer,
                      onPrayerPassed: () {
                        if (mounted) setState(() {});
                      },
                    ),
                    const SizedBox(height: 14),
                  ],
                  _locationCard(theme),
                  const SizedBox(height: 14),
                  _dateCard(theme),
                  const SizedBox(height: 14),
                  ...List.generate(
                    6,
                    (i) => Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: _prayerTile(theme, i, times[i], nextIndex),
                    ),
                  ),
                  const SizedBox(height: 7),
                  SizedBox(
                    height: 54,
                    child: FilledButton.icon(
                      onPressed: _toggleAllPrayerReminders,
                      style: FilledButton.styleFrom(
                        backgroundColor: _prayerNotifications.every((v) => v)
                            ? AppColors.cardTeal
                            : AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      icon: Icon(
                        _prayerNotifications.every((v) => v)
                            ? Icons.notifications_off_outlined
                            : Icons.notifications_active_rounded,
                      ),
                      label: Text(
                        _prayerNotifications.every((v) => v)
                            ? 'إيقاف أذان كل الصلوات'
                            : 'تفعيل الأذان لكل الصلوات',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _audioSettingsTile(theme),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, bool dark) => SizedBox(
    height: 220,
    child: Stack(
      fit: StackFit.expand,
      children: [
        ColorFiltered(
          colorFilter: ColorFilter.mode(
            AppColors.primary.withValues(alpha: dark ? .32 : .18),
            BlendMode.srcATop,
          ),
          child: Image.asset(
            'assets/images/features/prayer/prayer_header.jpg',
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) =>
                ColoredBox(color: dark ? AppColors.primary : AppColors.white),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                dark ? AppColors.primary : AppColors.white,
              ],
              stops: const [0, .92],
            ),
          ),
        ),
        Positioned(
          left: 18,
          top: 18,
          child: IconButton.filledTonal(
            onPressed: _selectCity,
            icon: const Icon(Icons.location_on_outlined),
            tooltip: 'اختيار المحافظة يدويًا',
            style: IconButton.styleFrom(
              foregroundColor: _accent(Theme.of(context)),
              backgroundColor: dark ? AppColors.cardTeal : AppColors.white,
              elevation: 3,
              shadowColor: AppColors.primary.withValues(alpha: .22),
            ),
          ),
        ),
        Positioned(
          left: 72,
          top: 18,
          child: IconButton.filledTonal(
            onPressed: () => context.push(AppRoutes.qibla),
            icon: const Icon(Icons.explore_outlined),
            tooltip: 'اتجاه القبلة',
            style: IconButton.styleFrom(
              foregroundColor: _accent(Theme.of(context)),
              backgroundColor: dark ? AppColors.cardTeal : AppColors.white,
              elevation: 3,
              shadowColor: AppColors.primary.withValues(alpha: .22),
            ),
          ),
        ),
        Positioned(
          right: 18,
          top: 18,
          child: IconButton.filledTonal(
            onPressed: () => context.push(AppRoutes.prayerAdherence),
            icon: const Icon(Icons.insights_rounded),
            tooltip: 'سجل الالتزام',
            style: IconButton.styleFrom(
              foregroundColor: _accent(Theme.of(context)),
              backgroundColor: dark ? AppColors.cardTeal : AppColors.white,
              elevation: 3,
              shadowColor: AppColors.primary.withValues(alpha: .22),
            ),
          ),
        ),
        Align(
          alignment: const Alignment(0, .44),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'مواقيت الصلاة',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.white,
                  shadows: const [
                    Shadow(color: Color(0x99000000), blurRadius: 8),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _city.name,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _locationCard(ThemeData theme) => InkWell(
    onTap: () => _detectLocation(openSettingsIfNeeded: true),
    borderRadius: BorderRadius.circular(18),
    child: _surface(
      theme,
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            Icon(Icons.location_city_rounded, color: _accent(theme)),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'موقعك الحالي',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    _city.name,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    _locating
                        ? 'جارٍ تحديد موقعك…'
                        : _locationMessage ??
                              (_locationDetected
                                  ? 'تم التحديد تلقائيًا'
                                  : 'اضغطي لتحديد موقعك تلقائيًا'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.my_location_rounded, color: _accent(theme)),
          ],
        ),
      ),
    ),
  );

  Widget _dateCard(ThemeData theme) => _surface(
    theme,
    Row(
      children: [
        IconButton(
          onPressed: () => _changeDate(_date.subtract(const Duration(days: 1))),
          icon: const Icon(Icons.chevron_left_rounded),
          color: _accent(theme),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Center(
            child: Text(
              _dateLabel(_date),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        IconButton(
          onPressed: () => _changeDate(_date.add(const Duration(days: 1))),
          icon: const Icon(Icons.chevron_right_rounded),
          color: _accent(theme),
        ),
      ],
    ),
  );

  Widget _audioSettingsTile(ThemeData theme) => _surface(
    theme,
    ListTile(
      leading: Icon(Icons.graphic_eq_rounded, color: _accent(theme)),
      title: const Text('إعدادات الأذان'),
      subtitle: Text(
        '$_selectedAdhanVoice · مستوى الصوت $_adhanVolumePercent%',
      ),
      trailing: Icon(Icons.tune_rounded, color: _accent(theme)),
      onTap: () => _chooseAdhanVoice(),
    ),
  );

  Widget _prayerTile(ThemeData theme, int index, DateTime time, int nextIndex) {
    final isNext =
        index == nextIndex && DateUtils.isSameDay(_date, DateTime.now());
    final reminderIndex = index == 0 ? 0 : index - 1;
    final canRemind = index != 1;
    final isReminderEnabled = canRemind && _prayerNotifications[reminderIndex];
    final tracksPrayer = index != 1;
    final prayerIndex = index > 1 ? index - 1 : index;
    final isChecked = tracksPrayer && _prayersChecked[prayerIndex];
    return _surface(
      theme,
      Semantics(
        label:
            '${_names[index]}، ${_time(time)}${isNext ? '، الصلاة القادمة' : ''}',
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
          child: Row(
            textDirection: TextDirection.ltr,
            children: [
              if (tracksPrayer)
                SizedBox(
                  width: 46,
                  child: IconButton(
                    tooltip: isChecked
                        ? 'إلغاء تسجيل ${_names[index]}'
                        : 'تسجيل ${_names[index]}',
                    onPressed: () => _togglePrayerCheck(prayerIndex),
                    icon: Icon(
                      isChecked
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      size: 27,
                    ),
                    color: isChecked
                        ? AppColors.gold
                        : theme.colorScheme.onSurfaceVariant.withValues(
                            alpha: .48,
                          ),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                  ),
                ),
              if (canRemind)
                SizedBox(
                  width: 46,
                  child: IconButton(
                    tooltip: isReminderEnabled
                        ? 'إيقاف أذان ${_names[index]} · ضغطة مطولة لإعداد الصوت'
                        : 'تفعيل أذان ${_names[index]} · ضغطة مطولة لإعداد الصوت',
                    onPressed: () => _togglePrayerReminder(
                      reminderIndex,
                      !isReminderEnabled,
                    ),
                    onLongPress: () => _chooseAdhanVoice(reminderIndex),
                    icon: Icon(
                      isReminderEnabled
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_none_rounded,
                      size: 27,
                    ),
                    color: isReminderEnabled
                        ? _accent(theme)
                        : theme.colorScheme.onSurfaceVariant.withValues(
                            alpha: .48,
                          ),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                  ),
                ),
              SizedBox(
                width: 70,
                child: Text(
                  _time(time),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Row(
                    children: [
                      Text(
                        _names[index],
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (isNext) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _accent(theme).withValues(alpha: .12),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: _accent(theme).withValues(alpha: .14),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Text(
                            'القادمة',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: _accent(theme),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _surface(ThemeData theme, Widget child) => Container(
    decoration: BoxDecoration(
      color: theme.brightness == Brightness.dark
          ? AppColors.cardTeal
          : AppColors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: theme.colorScheme.outlineVariant.withValues(alpha: .55),
      ),
      boxShadow: [
        BoxShadow(
          color: theme.colorScheme.shadow.withValues(
            alpha: theme.brightness == Brightness.dark ? .24 : .10,
          ),
          blurRadius: 18,
          spreadRadius: .5,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: child,
  );

  Color _accent(ThemeData theme) =>
      theme.brightness == Brightness.dark ? AppColors.gold : AppColors.primary;
}

class _PrayerLocationException implements Exception {
  const _PrayerLocationException(this.message);
  final String message;
}
