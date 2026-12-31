import 'package:doinondin/app_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
  });

  test('SQLite records persist and update across collection reads', () async {
    final database = AppDatabase.forTesting(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );

    await database.save(
      id: 'note-1',
      collection: 'notes',
      data: {'title': 'Hello', 'body': 'Saved note'},
    );

    var records = await database.list('notes');
    expect(records, hasLength(1));
    expect(records.single.data['title'], 'Hello');

    await database.save(
      id: 'note-1',
      collection: 'notes',
      data: {'title': 'Updated', 'body': 'Saved note'},
    );

    records = await database.list('notes');
    expect(records.single.data['title'], 'Updated');

    await database.delete('note-1');
    expect(await database.list('notes'), isEmpty);
    await database.close();
  });
}
