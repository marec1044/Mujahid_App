import 'package:flutter/services.dart';

class MusicDetectionPlatform {
  MusicDetectionPlatform._();

  static const MethodChannel _channel = MethodChannel(
    'com.example.mujahid/music_detection',
  );

  static Future<Map<String, dynamic>> getStatus() async {
    final result = await _channel.invokeMapMethod<String, dynamic>('getStatus');
    return result ?? const {};
  }

  static Future<bool> requestNotificationPermission() async =>
      await _channel.invokeMethod<bool>('requestNotificationPermission') ??
      false;

  static Future<void> beginSetup() => _channel.invokeMethod<void>('beginSetup');

  static Future<void> openNotificationAccessSettings() =>
      _channel.invokeMethod<void>('openNotificationAccessSettings');

  static Future<void> setMonitoringEnabled(bool enabled) =>
      _channel.invokeMethod<void>('setMonitoringEnabled', enabled);

  static Future<void> selectSurah(int surahNumber) =>
      _channel.invokeMethod<void>('selectSurah', surahNumber);

  static Future<bool> playSurah(int surahNumber) async =>
      await _channel.invokeMethod<bool>('playSurah', surahNumber) ?? false;

  static Future<String?> consumePendingAction() =>
      _channel.invokeMethod<String?>('consumePendingAction');

  static void setActionHandler(Future<void> Function(String action) handler) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onMusicAction' && call.arguments is String) {
        await handler(call.arguments as String);
        await _channel.invokeMethod<void>('clearPendingAction');
      }
    });
  }
}
