import 'dart:convert';

import 'package:flutter/services.dart';

import 'fajr_local_store.dart';

class FajrLocalPlatform {
  static const _channel = MethodChannel('com.example.mujahid/fajr_local');

  Future<FajrLocalContact?> pickContact() async {
    final value = await _channel.invokeMapMethod<String, Object?>(
      'pickContact',
    );
    if (value == null) return null;
    final name = value['name'] as String? ?? '';
    final phone = value['phone'] as String? ?? '';
    if (phone.trim().isEmpty) return null;
    return FajrLocalContact(
      id: '${DateTime.now().microsecondsSinceEpoch}',
      name: name.trim().isEmpty ? phone : name.trim(),
      phone: phone.trim(),
    );
  }

  Future<bool> requestCallPermissions() async =>
      await _channel.invokeMethod<bool>('requestCallPermissions') ?? false;

  Future<bool> canScheduleExactAlarms() async =>
      await _channel.invokeMethod<bool>('canScheduleExactAlarms') ?? false;

  Future<bool> requestExactAlarmAccess() async =>
      await _channel.invokeMethod<bool>('requestExactAlarmAccess') ?? false;

  Future<void> schedule(
    FajrLocalList list,
    List<Map<String, Object?>> schedules,
  ) async {
    final calls = <Map<String, String>>[];
    for (final contact in list.contacts) {
      for (var attempt = 0; attempt < contact.calls; attempt++) {
        calls.add({'name': contact.name, 'phone': contact.phone});
      }
    }
    await _channel.invokeMethod<void>('scheduleCalls', {
      'listId': list.id,
      'listName': list.name,
      'schedules': schedules,
      'callsJson': jsonEncode(calls),
      'intervalMinutes': list.intervalMinutes,
      'repeatDays': list.weekDays,
      'allPrayers': list.allPrayers,
    });
  }

  Future<void> cancel(String listId) =>
      _channel.invokeMethod<void>('cancelCalls', {'listId': listId});
}
