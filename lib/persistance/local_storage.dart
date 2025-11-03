import 'dart:convert';
import 'dart:io';

import 'package:asset_manager/utils/logger.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as sqflite;

class LocalStorage {
  LocalStorage._internal();
  static final LocalStorage _instance = LocalStorage._internal();
  factory LocalStorage() => _instance;

  sqflite.Database? _database;

  Future<sqflite.Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<sqflite.Database> _initDatabase() async {
    final dbDir = await sqflite.getDatabasesPath();
    // Ensure the directory exists (sometimes not created yet on fresh installs)
    await Directory(dbDir).create(recursive: true);

    final path = p.join(dbDir, 'local_storage.db'); // ✅ proper join
    Logger.info('[DB] Opening: $path');

    return await sqflite.openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future _onCreate(sqflite.Database db, int version) async {
    // Create base tables if you have any fixed ones; otherwise they’re created lazily
  }

  Future<void> _createTableIfNotExists({
    required String tableName,
    required Map<String, dynamic> item,
  }) async {
    final columns = item.keys.where((k) => k != 'id').map((key) {
      if (item[key] is bool) return '$key TINYINT';
      return '$key TEXT';
    }).join(', ');

    final db = await database;
    final tableExists = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name=?",
      [tableName],
    );

    if (tableExists.isEmpty) {
      Logger.info("$tableName does not exist, creating table...");
      await db.execute('''
        CREATE TABLE $tableName (
          id TEXT PRIMARY KEY,
          date_added TEXT,
          last_updated TEXT,
          $columns
        )
      ''');
    }
  }

  Map<String, dynamic> _serializeItem(Map<String, dynamic> item) {
    final out = <String, dynamic>{};
    item.forEach((k, v) {
      if (v is List || v is Map) {
        out[k] = jsonEncode(v);
      } else if (v is bool) {
        out[k] = v ? 1 : 0;
      } else {
        out[k] = v;
      }
    });
    return out;
  }

  Map<String, dynamic> _deserializeItem(Map<String, dynamic> item) {
    final out = <String, dynamic>{};
    item.forEach((k, v) {
      if (v is String) {
        try {
          out[k] = jsonDecode(v);
        } catch (_) {
          out[k] = v;
        }
      } else if (v is int && (v == 0 || v == 1)) {
        // ⚠️ If you have non-boolean 0/1 fields, special-case them by key
        out[k] = v == 1;
      } else {
        out[k] = v;
      }
    });
    return out;
  }

  Future<int> insertItem({
    required String tableName,
    required Map<String, dynamic> item,
    required String id,
    bool updateFallback = false,
  }) async {
    final db = await database;
    await _createTableIfNotExists(tableName: tableName, item: item);

    final now = DateTime.now().toIso8601String();
    item['date_added'] = now;
    item['last_updated'] = now;
    item['id'] = id;

    final serialized = _serializeItem(item);

    final exists = await this.exists(tableName: tableName, id: id);
    if (exists) {
      if (!updateFallback) return -1;
      return await db.update(
        tableName,
        serialized,
        where: 'id = ?',
        whereArgs: [id],
      );
    }

    return await db.insert(
      tableName,
      serialized,
      conflictAlgorithm: sqflite.ConflictAlgorithm.replace,
    );
  }

  Future<bool> exists({
    required String tableName,
    required String id,
  }) async {
    final db = await database;
    final result = await db.query(
      tableName,
      where: 'id = ?',
      whereArgs: [id],
    );
    return result.isNotEmpty;
  }

  Future<int> insertItemList({
    required String tableName,
    required List<Map<String, dynamic>> items,
  }) async {
    if (items.isEmpty) return 0;
    final db = await database;

    await _createTableIfNotExists(tableName: tableName, item: items.first);

    final batch = db.batch();
    for (final it in items) {
      final now = DateTime.now().toIso8601String();
      it['date_added'] = now;
      it['last_updated'] = now;
      it['id'] = it['id'] ?? DateTime.now().millisecondsSinceEpoch.toString();

      batch.insert(
        tableName,
        _serializeItem(it),
        conflictAlgorithm: sqflite.ConflictAlgorithm.replace,
      );
    }
    final results = await batch.commit(noResult: true);
    return results.length;
  }

  Future<bool> tableExists({required String tableName}) async {
    final db = await database;
    final result = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name=?",
      [tableName],
    );
    return result.isNotEmpty;
  }

  Future<List<Map<String, dynamic>>> getItems({
    required String tableName,
  }) async {
    if (!(await tableExists(tableName: tableName))) return [];
    final db = await database;
    final rows = await db.query(tableName);
    return rows.map(_deserializeItem).toList();
  }

  Future<int> updateItem({
    required String tableName,
    required String id,
    required Map<String, dynamic> item,
  }) async {
    final db = await database;
    item['last_updated'] = DateTime.now().toIso8601String();
    return await db.update(
      tableName,
      _serializeItem(item),
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteItem({
    required String tableName,
    required String id,
  }) async {
    final db = await database;
    return await db.delete(tableName, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> deleteItemList({
    required String tableName,
    required List<String> ids,
  }) async {
    final db = await database;
    final batch = db.batch();
    for (final id in ids) {
      batch.delete(tableName, where: 'id = ?', whereArgs: [id]);
    }
    final results = await batch.commit(noResult: true);
    return results.length;
  }

  Future<int> deleteAllItems({required String tableName}) async {
    final db = await database;
    return await db.delete(tableName);
  }

  Future<void> deleteTable({required String tableName}) async {
    final db = await database;
    await db.execute('DROP TABLE IF EXISTS $tableName');
  }

  Future<Map<String, dynamic>?> getItem({
    required String tableName,
    String? fieldName = 'id',
    required String fieldValue,
  }) async {
    final db = await database;
    final res = await db.query(
      tableName,
      where: '$fieldName = ?',
      whereArgs: [fieldValue],
    );
    return res.isNotEmpty ? _deserializeItem(res.first) : null;
  }
}