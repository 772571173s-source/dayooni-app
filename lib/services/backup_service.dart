import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import '../models/debt_entity.dart';
import '../models/debt_transaction.dart';
import 'database_service.dart';

class BackupData {
  final List<DebtEntity> entities;
  final List<DebtTransaction> transactions;

  BackupData({required this.entities, required this.transactions});
}

class BackupService {
  Future<String> exportBackup({
    required List<DebtEntity> entities,
    required List<DebtTransaction> transactions,
  }) async {
    final now = DateTime.now();
    final fileName =
        'dayooni_backup_${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}-'
        '${now.minute.toString().padLeft(2, '0')}.json';

    final json = {
      'app': 'Dayooni',
      'version': 1,
      'exported_at': now.toIso8601String(),
      'entities': entities.map((e) => e.toJson()).toList(),
      'transactions': transactions.map((t) => t.toJson()).toList(),
    };

    final jsonString = const JsonEncoder.withIndent('  ').convert(json);

    final file = File('${Directory.systemTemp.path}/$fileName');
    await file.writeAsString(jsonString);

    debugPrint('Backup saved to: ${file.path}');

    return file.path;
  }

  Future<BackupData> importBackup(String jsonString) async {
    dynamic json;
    try {
      json = jsonDecode(jsonString);
    } catch (_) {
      throw FormatException('الملف غير صالح: نص JSON غير صحيح');
    }

    if (json is! Map<String, dynamic>) {
      throw FormatException('الملف غير صالح: يجب أن يكون JSON object');
    }

    if (json['app'] != 'Dayooni') {
      throw FormatException('هذه النسخة من تطبيق آخر أو غير مدعومة');
    }

    if (json['version'] != 1) {
      throw FormatException('إصدار غير مدعوم. الإصدارات المدعومة: 1');
    }

    if (json['entities'] is! List || json['transactions'] is! List) {
      throw FormatException('الملف غير صالح: البيانات مفقودة');
    }

    final entities = (json['entities'] as List)
        .map((e) => DebtEntity.fromJson(e as Map<String, dynamic>))
        .toList();
    final transactions = (json['transactions'] as List)
        .map((t) => DebtTransaction.fromJson(t as Map<String, dynamic>))
        .toList();

    final db = await DatabaseService().database;
    await db.transaction((txn) async {
      await txn.delete('debt_entities');
      await txn.delete('debt_transactions');

      for (final entity in entities) {
        await txn.insert('debt_entities', entity.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final transaction in transactions) {
        await txn.insert('debt_transactions', transaction.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });

    debugPrint(
        'Import successful: ${entities.length} entities, ${transactions.length} transactions');

    return BackupData(entities: entities, transactions: transactions);
  }

  Future<String> exportDatabase() async {
    final db = DatabaseService();
    final now = DateTime.now();
    final fileName =
        'dayooni_backup_${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}-'
        '${now.minute.toString().padLeft(2, '0')}.db';

    final sourcePath = await db.getDatabasePath();
    final targetPath = '${Directory.systemTemp.path}/$fileName';

    await File(sourcePath).copy(targetPath);
    debugPrint('Database backup saved to: $targetPath');

    return targetPath;
  }

  Future<void> importDatabase(String sourcePath) async {
    final tempDir = Directory.systemTemp.path;
    final tempFile =
        '$tempDir/dayooni_import_${DateTime.now().millisecondsSinceEpoch}.db';

    try {
      await File(sourcePath).copy(tempFile);

      Database? validationDb;
      try {
        validationDb = await openDatabase(tempFile);
        final tables = await validationDb.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='table' "
          "AND name IN ('debt_entities', 'debt_transactions')",
        );
        final tableNames =
            tables.map((t) => t['name'] as String).toSet();
        if (!tableNames.contains('debt_entities') ||
            !tableNames.contains('debt_transactions')) {
          throw FormatException('ملف قاعدة البيانات غير صالح');
        }
      } finally {
        await validationDb?.close();
      }

      final dbService = DatabaseService();
      final targetPath = await dbService.getDatabasePath();

      await dbService.closeDatabase();
      await File(tempFile).copy(targetPath);

      await dbService.database;

      debugPrint('Database import successful from: $sourcePath');
    } finally {
      final temp = File(tempFile);
      if (await temp.exists()) {
        await temp.delete();
      }
    }
  }
}
