import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../shared/utils/arabic_digits.dart';

/// Authoritative local preferences for scheduled adhkar notifications.
class AdhkarScheduleStore extends ChangeNotifier {
  AdhkarScheduleStore._();
  @visibleForTesting
  AdhkarScheduleStore.test();
  static final instance = AdhkarScheduleStore._();
  static const _storageKey = 'adhkar_schedule_v1';
  static const defaultMorningTime = '06:30';
  static const defaultEveningTime = '16:30';
  bool _morningEnabled = true;
  bool _eveningEnabled = true;
  String _morningTime = defaultMorningTime;
  String _eveningTime = defaultEveningTime;
  bool _generalEnabled = false;
  String _startTime = '06:00';
  String _endTime = '22:00';
  int _intervalMinutes = 30;
  bool _salawatEnabled = false;
  int _salawatIntervalMinutes = 60;
  bool _loaded = false;
  bool _busy = false;
  bool _notificationsAllowed = true;
  String? error;
  Future<void> Function(bool requestPermission)? onScheduleChanged;

  bool get isLoaded => _loaded;
  bool get busy => _busy;
  bool get notificationsAllowed => _notificationsAllowed;
  void setNotificationsAllowed(bool value) {
    if (_notificationsAllowed == value) return;
    _notificationsAllowed = value;
    notifyListeners();
  }

  bool get enabled => _morningEnabled && _eveningEnabled;
  bool get hasLegacyPartialSchedule => _morningEnabled != _eveningEnabled;
  bool isMorningEnabled() => _morningEnabled;
  bool isEveningEnabled() => _eveningEnabled;
  bool get generalEnabled => _generalEnabled;
  String get morningTime => _morningTime;
  String get eveningTime => _eveningTime;
  String get startTime => _startTime;
  String get endTime => _endTime;
  int get intervalMinutes => _intervalMinutes;
  bool get salawatEnabled => _salawatEnabled;
  int get salawatIntervalMinutes => _salawatIntervalMinutes;

  Map<String, dynamic> _snapshot() => {
    'morningEnabled': _morningEnabled,
    'eveningEnabled': _eveningEnabled,
    'morningTime': _morningTime,
    'eveningTime': _eveningTime,
    'generalEnabled': _generalEnabled,
    'startTime': _startTime,
    'endTime': _endTime,
    'intervalMinutes': _intervalMinutes,
    'salawatEnabled': _salawatEnabled,
    'salawatIntervalMinutes': _salawatIntervalMinutes,
  };
  String _time(dynamic value, String fallback) {
    final parsed = value is String ? parseAdhkarTime(value) : null;
    return parsed == null ? fallback : adhkarTimeToHhmm(parsed);
  }

  void _restore(Map value) {
    _morningEnabled = value['morningEnabled'] != false;
    _eveningEnabled = value['eveningEnabled'] != false;
    _morningTime = _time(value['morningTime'], defaultMorningTime);
    _eveningTime = _time(value['eveningTime'], defaultEveningTime);
    _generalEnabled = value['generalEnabled'] == true;
    _startTime = _time(value['startTime'], '06:00');
    _endTime = _time(value['endTime'], '22:00');
    if (_startTime == _endTime) {
      _startTime = '06:00';
      _endTime = '22:00';
    }
    _intervalMinutes = [10, 30, 90].contains(value['intervalMinutes'])
        ? value['intervalMinutes'] as int
        : 30;
    _salawatEnabled = value['salawatEnabled'] == true;
    _salawatIntervalMinutes =
        value['salawatIntervalMinutes'] is int &&
            (value['salawatIntervalMinutes'] as int) >= 1 &&
            (value['salawatIntervalMinutes'] as int) <= 1440
        ? value['salawatIntervalMinutes'] as int
        : 60;
  }

  Future<void> load() async {
    if (_busy) return;
    error = null;
    _restore({});
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null) {
        final value = jsonDecode(raw);
        if (value is Map) _restore(value);
      }
    } catch (_) {
      error = 'تعذّر تحميل الإعدادات؛ راجع اختياراتك.';
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_storageKey, jsonEncode(_snapshot()))) {
      throw StateError('تعذّر حفظ الإعدادات');
    }
  }

  Future<void> _change(
    VoidCallback change, {
    bool requestPermission = false,
  }) async {
    if (_busy) return;
    final previous = _snapshot();
    change();
    if (_startTime == _endTime) {
      _restore(previous);
      error = 'اختَر وقت نهاية مختلفًا عن البداية.';
      notifyListeners();
      return;
    }
    _busy = true;
    error = null;
    notifyListeners();
    try {
      await _persist();
      await onScheduleChanged?.call(requestPermission);
    } catch (failure) {
      _restore(previous);
      try {
        await _persist();
        await onScheduleChanged?.call(false);
      } catch (_) {
        /* The visible failure remains available for retry. */
      }
      error = 'تعذّر تطبيق الإعدادات: $failure';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> setEnabled(bool value) => _change(() {
    _morningEnabled = value;
    _eveningEnabled = value;
  }, requestPermission: value);
  Future<void> setGeneralEnabled(bool value) =>
      _change(() => _generalEnabled = value, requestPermission: value);
  Future<void> setMorningEnabled(bool value) =>
      _change(() => _morningEnabled = value, requestPermission: value);
  Future<void> setEveningEnabled(bool value) =>
      _change(() => _eveningEnabled = value, requestPermission: value);
  Future<void> setMorningTime(String value) =>
      _change(() => _morningTime = _time(value, _morningTime));
  Future<void> setEveningTime(String value) =>
      _change(() => _eveningTime = _time(value, _eveningTime));
  Future<void> setStartTime(String value) =>
      _change(() => _startTime = _time(value, _startTime));
  Future<void> setEndTime(String value) =>
      _change(() => _endTime = _time(value, _endTime));
  Future<void> setIntervalMinutes(int value) => _change(() {
    if ([10, 30, 90].contains(value)) _intervalMinutes = value;
  });
  Future<bool> saveSalawatSettings({
    required bool enabled,
    required int intervalMinutes,
  }) async {
    if (_busy) return false;
    if (intervalMinutes < 1 || intervalMinutes > 1440) {
      error = 'أدخل مدة صحيحة من دقيقة إلى ١٤٤٠ دقيقة.';
      notifyListeners();
      return false;
    }
    await _change(() {
      _salawatEnabled = enabled;
      _salawatIntervalMinutes = intervalMinutes;
    }, requestPermission: enabled);
    return error == null;
  }

  Future<void> setSalawatEnabled(bool value) =>
      _change(() => _salawatEnabled = value, requestPermission: value);
  Future<void> setSalawatIntervalMinutes(int value) => _change(() {
    if (value >= 1 && value <= 1440) _salawatIntervalMinutes = value;
  });
}

/// Parses a stored `"HH:mm"` time into a [TimeOfDay], or returns null.
TimeOfDay? parseAdhkarTime(String hhmm) {
  final parts = hhmm.split(':');
  if (parts.length != 2) return null;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null ||
      minute == null ||
      hour < 0 ||
      hour > 23 ||
      minute < 0 ||
      minute > 59) {
    return null;
  }
  return TimeOfDay(hour: hour, minute: minute);
}

/// Formats a stored `"HH:mm"` time for display, e.g. `٦:٣٠ صباحًا`.
String formatAdhkarTime(String hhmm) {
  final time = parseAdhkarTime(hhmm);
  if (time == null) return hhmm;
  final displayHour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  final period = time.hour < 12 ? 'صباحًا' : 'مساءً';
  return '${arabicDigits(displayHour)}:${arabicDigits(time.minute).padLeft(2, '٠')} $period';
}

/// Converts a [TimeOfDay] back to the stored `"HH:mm"` format.
String adhkarTimeToHhmm(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
