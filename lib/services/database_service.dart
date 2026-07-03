import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:uuid/uuid.dart';
import '../models/debt_entity.dart';
import '../models/debt_transaction.dart';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'dayooni.db');

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE debt_entities (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE debt_transactions (
            id TEXT PRIMARY KEY,
            entity_id TEXT NOT NULL,
            type TEXT NOT NULL,
            amount REAL NOT NULL,
            note TEXT,
            created_at TEXT NOT NULL,
            FOREIGN KEY (entity_id) REFERENCES debt_entities(id) ON DELETE CASCADE
          )
        ''');
      },
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future<List<DebtEntity>> getEntities() async {
    final db = await database;
    final maps = await db.query('debt_entities', orderBy: 'updated_at DESC');
    return maps.map((map) => DebtEntity.fromMap(map)).toList();
  }

  Future<DebtEntity> addEntity(String name) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final entity = DebtEntity(
      id: const Uuid().v4(),
      name: name,
      createdAt: now,
      updatedAt: now,
    );
    await db.insert('debt_entities', entity.toMap());
    return entity;
  }

  Future<void> updateEntityName(String id, String name) async {
    final db = await database;
    await db.update(
      'debt_entities',
      {'name': name, 'updated_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteEntity(String id) async {
    final db = await database;
    await db.delete('debt_transactions', where: 'entity_id = ?', whereArgs: [id]);
    await db.delete('debt_entities', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteTransactionsForEntity(String entityId) async {
    final db = await database;
    await db.delete('debt_transactions',
        where: 'entity_id = ?', whereArgs: [entityId]);
    await db.update(
      'debt_entities',
      {'updated_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [entityId],
    );
  }

  Future<List<DebtTransaction>> getTransactions(String entityId) async {
    final db = await database;
    final maps = await db.query(
      'debt_transactions',
      where: 'entity_id = ?',
      whereArgs: [entityId],
      orderBy: 'created_at DESC',
    );
    return maps.map((map) => DebtTransaction.fromMap(map)).toList();
  }

  Future<DebtTransaction> addTransaction({
    required String entityId,
    required String type,
    required double amount,
    String? note,
  }) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final transaction = DebtTransaction(
      id: const Uuid().v4(),
      entityId: entityId,
      type: type,
      amount: amount,
      note: note,
      createdAt: now,
    );
    await db.insert('debt_transactions', transaction.toMap());
    await db.update(
      'debt_entities',
      {'updated_at': now},
      where: 'id = ?',
      whereArgs: [entityId],
    );
    return transaction;
  }

  Future<double> getBalance(String entityId) async {
    final db = await database;
    final result = await db.rawQuery('''
      SELECT 
        COALESCE(SUM(CASE WHEN type = 'debt' THEN amount ELSE 0 END), 0) -
        COALESCE(SUM(CASE WHEN type = 'payment' THEN amount ELSE 0 END), 0) as balance
      FROM debt_transactions
      WHERE entity_id = ?
    ''', [entityId]);
    return (result.first['balance'] as num).toDouble();
  }

  Future<double> getTotalDebts() async {
    final db = await database;
    final result = await db.rawQuery('''
      SELECT 
        COALESCE(SUM(CASE WHEN type = 'debt' THEN amount ELSE 0 END), 0) -
        COALESCE(SUM(CASE WHEN type = 'payment' THEN amount ELSE 0 END), 0) as balance
      FROM debt_transactions
    ''');
    return (result.first['balance'] as num).toDouble();
  }

  Future<Map<String, double>> getAllBalances() async {
    final db = await database;
    final result = await db.rawQuery('''
      SELECT entity_id,
        COALESCE(SUM(CASE WHEN type = 'debt' THEN amount ELSE 0 END), 0) -
        COALESCE(SUM(CASE WHEN type = 'payment' THEN amount ELSE 0 END), 0) as balance
      FROM debt_transactions
      GROUP BY entity_id
    ''');
    final map = <String, double>{};
    for (final row in result) {
      map[row['entity_id'] as String] = (row['balance'] as num).toDouble();
    }
    return map;
  }

  Future<List<DebtEntity>> getAllEntities() async {
    return getEntities();
  }

  Future<List<DebtTransaction>> getAllTransactions() async {
    final db = await database;
    final maps = await db.query('debt_transactions', orderBy: 'created_at DESC');
    return maps.map((map) => DebtTransaction.fromMap(map)).toList();
  }

  Future<void> clearAll() async {
    final db = await database;
    await db.delete('debt_transactions');
    await db.delete('debt_entities');
  }

  Future<void> closeDatabase() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }

  Future<String> getDatabasePath() async {
    final dbPath = await getDatabasesPath();
    return join(dbPath, 'dayooni.db');
  }

  Future<void> insertEntity(DebtEntity entity) async {
    final db = await database;
    await db.insert('debt_entities', entity.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> insertTransaction(DebtTransaction transaction) async {
    final db = await database;
    await db.insert('debt_transactions', transaction.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
