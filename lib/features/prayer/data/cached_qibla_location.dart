import 'package:adhan_dart/adhan_dart.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CachedQiblaLocation {
  const CachedQiblaLocation({
    required this.latitude,
    required this.longitude,
    required this.updatedAt,
  });

  final double latitude;
  final double longitude;
  final DateTime updatedAt;

  bool isRecent({DateTime? now}) {
    final age = (now ?? DateTime.now()).difference(updatedAt);
    return !age.isNegative && age <= const Duration(hours: 24);
  }

  double get bearing => Qibla.qibla(Coordinates(latitude, longitude));

  static const _latitudeKey = 'qibla_cached_latitude';
  static const _longitudeKey = 'qibla_cached_longitude';
  static const _updatedAtKey = 'qibla_cached_location_time';

  static Future<CachedQiblaLocation?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final latitude = prefs.getDouble(_latitudeKey);
    final longitude = prefs.getDouble(_longitudeKey);
    final updatedAtMillis = prefs.getInt(_updatedAtKey);
    if (latitude == null || longitude == null || updatedAtMillis == null) {
      return null;
    }
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      return null;
    }
    return CachedQiblaLocation(
      latitude: latitude,
      longitude: longitude,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(updatedAtMillis),
    );
  }

  static Future<void> save({
    required double latitude,
    required double longitude,
    required DateTime updatedAt,
  }) async {
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      throw RangeError('Invalid latitude or longitude.');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_latitudeKey, latitude);
    await prefs.setDouble(_longitudeKey, longitude);
    await prefs.setInt(_updatedAtKey, updatedAt.millisecondsSinceEpoch);
  }
}
