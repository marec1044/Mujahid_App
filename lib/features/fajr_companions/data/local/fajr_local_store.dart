import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class FajrLocalContact {
  const FajrLocalContact({
    required this.id,
    required this.name,
    required this.phone,
    this.calls = 1,
  });

  final String id;
  final String name;
  final String phone;
  final int calls;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'calls': calls,
  };

  factory FajrLocalContact.fromJson(Map<String, dynamic> json) =>
      FajrLocalContact(
        id: json['id'] as String,
        name: json['name'] as String,
        phone: json['phone'] as String,
        calls: (json['calls'] as num?)?.toInt() ?? 1,
      );
}

class FajrLocalList {
  const FajrLocalList({
    required this.id,
    required this.name,
    this.prayerName = 'الفجر',
    this.allPrayers = false,
    required this.hour,
    required this.minute,
    required this.weekDays,
    required this.contacts,
    required this.enabled,
    required this.intervalMinutes,
  });

  final String id;
  final String name;
  final String prayerName;
  final bool allPrayers;
  final int hour;
  final int minute;
  final List<int> weekDays;
  final List<FajrLocalContact> contacts;
  final bool enabled;
  final int intervalMinutes;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'prayerName': prayerName,
    'allPrayers': allPrayers,
    'hour': hour,
    'minute': minute,
    'weekDays': weekDays,
    'contacts': contacts.map((contact) => contact.toJson()).toList(),
    'enabled': enabled,
    'intervalMinutes': intervalMinutes,
  };

  factory FajrLocalList.fromJson(Map<String, dynamic> json) => FajrLocalList(
    id: json['id'] as String,
    name: json['name'] as String? ?? 'صحبة الصلاة',
    prayerName: json['prayerName'] as String? ?? 'الفجر',
    allPrayers: json['allPrayers'] as bool? ?? false,
    hour: (json['hour'] as num?)?.toInt() ?? 5,
    minute: (json['minute'] as num?)?.toInt() ?? 0,
    weekDays: (json['weekDays'] as List? ?? const [1, 2, 3, 4, 5, 6, 7])
        .map((day) => (day as num).toInt())
        .toList(),
    contacts: (json['contacts'] as List? ?? const [])
        .map(
          (contact) => FajrLocalContact.fromJson(
            Map<String, dynamic>.from(contact as Map),
          ),
        )
        .toList(),
    enabled: json['enabled'] as bool? ?? false,
    intervalMinutes: (json['intervalMinutes'] as num?)?.toInt() ?? 5,
  );

  FajrLocalList copyWith({
    String? id,
    String? name,
    String? prayerName,
    bool? allPrayers,
    int? hour,
    int? minute,
    List<int>? weekDays,
    List<FajrLocalContact>? contacts,
    bool? enabled,
    int? intervalMinutes,
  }) => FajrLocalList(
    id: id ?? this.id,
    name: name ?? this.name,
    prayerName: prayerName ?? this.prayerName,
    allPrayers: allPrayers ?? this.allPrayers,
    hour: hour ?? this.hour,
    minute: minute ?? this.minute,
    weekDays: weekDays ?? this.weekDays,
    contacts: contacts ?? this.contacts,
    enabled: enabled ?? this.enabled,
    intervalMinutes: intervalMinutes ?? this.intervalMinutes,
  );
}

class FajrLocalHistoryItem {
  const FajrLocalHistoryItem({
    required this.listName,
    required this.contactName,
    required this.phone,
    required this.startedAt,
    required this.status,
  });

  final String listName;
  final String contactName;
  final String phone;
  final DateTime startedAt;
  final String status;

  Map<String, Object?> toJson() => {
    'listName': listName,
    'contactName': contactName,
    'phone': phone,
    'startedAt': startedAt.toIso8601String(),
    'status': status,
  };

  factory FajrLocalHistoryItem.fromJson(Map<String, dynamic> json) =>
      FajrLocalHistoryItem(
        listName: json['listName'] as String? ?? 'صحبة الصلاة',
        contactName: json['contactName'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        startedAt:
            DateTime.tryParse(json['startedAt'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        status: json['status'] as String? ?? 'started',
      );
}

class FajrLocalStore {
  static const _listsKey = 'fajr_local_lists';
  static const _historyKey = 'fajr_local_history';

  Future<List<FajrLocalList>> loadLists() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_listsKey);
    if (raw == null) return const [];
    try {
      return (jsonDecode(raw) as List)
          .map(
            (item) =>
                FajrLocalList.fromJson(Map<String, dynamic>.from(item as Map)),
          )
          .toList();
    } on FormatException {
      return const [];
    }
  }

  Future<void> saveLists(List<FajrLocalList> lists) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _listsKey,
      jsonEncode(lists.map((list) => list.toJson()).toList()),
    );
  }

  Future<List<FajrLocalHistoryItem>> loadHistory() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.reload();
    final raw = preferences.getString(_historyKey);
    if (raw == null) return const [];
    try {
      return (jsonDecode(raw) as List)
          .map(
            (item) => FajrLocalHistoryItem.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
    } on FormatException {
      return const [];
    }
  }

  Future<void> addHistory(FajrLocalHistoryItem item) async {
    final preferences = await SharedPreferences.getInstance();
    final history = await loadHistory();
    final updated = [item, ...history].take(500).toList();
    await preferences.setString(
      _historyKey,
      jsonEncode(updated.map((entry) => entry.toJson()).toList()),
    );
  }

  Future<void> clearHistory() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_historyKey);
  }
}
