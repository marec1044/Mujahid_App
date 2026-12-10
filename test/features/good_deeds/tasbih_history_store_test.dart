import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/good_deeds/presentation/state/tasbih_history_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  TasbihHistoryEntry entry({
    String dhikr = 'سبحان الله',
    int target = 33,
    int count = 10,
    DateTime? savedAt,
  }) {
    return TasbihHistoryEntry(
      dhikr: dhikr,
      target: target,
      count: count,
      savedAt: savedAt ?? DateTime(2026, 12, 7, 9, 5),
    );
  }

  test('saves entries newest first with their date', () async {
    final store = TasbihHistoryStore();

    await store.add(entry(count: 5, savedAt: DateTime(2026, 12, 1, 9, 5)));
    await store.add(
      entry(
        dhikr: 'أستغفر الله',
        count: 33,
        savedAt: DateTime(2026, 12, 7, 18, 30),
      ),
    );

    final entries = await store.load();

    expect(entries, hasLength(2));
    expect(entries.first.dhikr, 'أستغفر الله');
    expect(entries.first.count, 33);
    expect(entries.first.savedAt, DateTime(2026, 12, 7, 18, 30));
    expect(entries.last.dhikr, 'سبحان الله');
    expect(entries.last.count, 5);
  });

  test('keeps unlimited entries with their real count', () async {
    final store = TasbihHistoryStore();

    await store.add(entry(target: 0, count: 250));

    final entries = await store.load();

    expect(entries.single.isUnlimited, isTrue);
    expect(entries.single.count, 250);
  });

  test('clear removes every saved entry', () async {
    final store = TasbihHistoryStore();
    await store.add(entry());
    await store.add(entry(dhikr: 'لا إله إلا الله'));

    await store.clear();

    expect(await store.load(), isEmpty);
  });

  test('ignores corrupted history', () async {
    SharedPreferences.setMockInitialValues({
      TasbihHistoryStore.storageKey: 'not-json',
    });

    expect(await TasbihHistoryStore().load(), isEmpty);
  });

  test('drops malformed entries while keeping the valid ones', () async {
    SharedPreferences.setMockInitialValues({
      TasbihHistoryStore.storageKey:
          '[{"dhikr":"","target":33,"count":1},'
          '{"dhikr":"سبحان الله","target":33,"count":7,'
          '"savedAt":"2026-12-07T09:05:00.000"}]',
    });

    final entries = await TasbihHistoryStore().load();

    expect(entries, hasLength(1));
    expect(entries.single.dhikr, 'سبحان الله');
    expect(entries.single.count, 7);
  });
}
