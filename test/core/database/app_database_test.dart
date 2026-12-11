import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/core/database/app_database.dart';

void main() {
  test('inserts and reads a throwaway row through native SQLite', () async {
    final database = AppDatabase.inMemory();
    addTearDown(database.close);

    await database
        .into(database.throwawayEntries)
        .insert(
          ThrowawayEntriesCompanion.insert(value: 'drift pipeline works'),
        );

    final rows = await database.select(database.throwawayEntries).get();

    expect(rows, hasLength(1));
    expect(rows.single.id, 1);
    expect(rows.single.value, 'drift pipeline works');
  });
}
