import 'dart:convert';
// ignore_for_file: prefer_initializing_formals

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

class AppRecord {
  const AppRecord({
    required this.id,
    required this.collection,
    required this.data,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String collection;
  final Map<String, dynamic> data;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory AppRecord.fromRow(Map<String, Object?> row) {
    final decoded = jsonDecode(row['data']! as String);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Stored record data must be a JSON object');
    }
    return AppRecord(
      id: row['id']! as String,
      collection: row['collection']! as String,
      data: decoded,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at']! as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row['updated_at']! as int),
    );
  }
}

class AppDatabase {
  AppDatabase._({DatabaseFactory? factory, String? databasePath})
    : _factory = factory,
      _databasePath = databasePath;

  static final AppDatabase instance = AppDatabase._();
  static const _databaseName = 'doinondin.db';
  static const _databaseVersion = 1;
  final DatabaseFactory? _factory;
  final String? _databasePath;
  Database? _database;
  Future<Database>? _opening;

  @visibleForTesting
  factory AppDatabase.forTesting({
    required DatabaseFactory factory,
    required String databasePath,
  }) => AppDatabase._(factory: factory, databasePath: databasePath);

  Future<Database> get database async {
    final existing = _database;
    if (existing != null) return existing;
    return _opening ??= _open();
  }

  Future<Database> _open() async {
    try {
      final factory = _factory;
      final databasePath =
          _databasePath ??
          path.join(
            await (factory?.getDatabasesPath() ?? getDatabasesPath()),
            _databaseName,
          );
      final options = OpenDatabaseOptions(
        version: _databaseVersion,
        onCreate: (db, version) async {
          await db.execute('''
          CREATE TABLE records (
            id TEXT PRIMARY KEY,
            collection TEXT NOT NULL,
            data TEXT NOT NULL,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
          await db.execute(
            'CREATE INDEX records_collection_updated '
            'ON records(collection, updated_at DESC)',
          );
        },
      );
      final opened = factory == null
          ? await openDatabase(databasePath, options: options)
          : await factory.openDatabase(databasePath, options: options);
      _database = opened;
      return opened;
    } catch (_) {
      _opening = null;
      rethrow;
    }
  }

  Future<List<AppRecord>> list(String collection) async {
    final db = await database;
    final rows = await db.query(
      'records',
      where: 'collection = ?',
      whereArgs: [collection],
      orderBy: 'updated_at DESC',
    );
    return rows.map(AppRecord.fromRow).toList(growable: false);
  }

  Future<AppRecord?> get(String id) async {
    final db = await database;
    final rows = await db.query(
      'records',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : AppRecord.fromRow(rows.single);
  }

  Future<void> save({
    required String id,
    required String collection,
    required Map<String, dynamic> data,
  }) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    final previous = await get(id);
    await db.insert('records', {
      'id': id,
      'collection': collection,
      'data': jsonEncode(data),
      'created_at': previous?.createdAt.millisecondsSinceEpoch ?? now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> delete(String id) async {
    final db = await database;
    await db.delete('records', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> close() async {
    final db = _database;
    if (db == null) return;
    await db.close();
    _database = null;
    _opening = null;
  }
}
