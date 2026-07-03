import 'package:flutter_test/flutter_test.dart';
import 'package:dayooni_app/models/debt_entity.dart';
import 'package:dayooni_app/models/debt_transaction.dart';

void main() {
  group('DebtEntity', () {
    test('fromMap and toMap work correctly', () {
      final entity = DebtEntity(
        id: '123',
        name: 'بقالة',
        createdAt: '2024-01-01T00:00:00.000',
        updatedAt: '2024-01-01T00:00:00.000',
      );
      final map = entity.toMap();
      final fromMap = DebtEntity.fromMap(map);
      expect(fromMap.id, entity.id);
      expect(fromMap.name, entity.name);
      expect(fromMap.createdAt, entity.createdAt);
    });

    test('fromJson and toJson work correctly', () {
      final entity = DebtEntity(
        id: '456',
        name: 'صيدلية',
        createdAt: '2024-01-01T00:00:00.000',
        updatedAt: '2024-01-01T00:00:00.000',
      );
      final json = entity.toJson();
      final fromJson = DebtEntity.fromJson(json);
      expect(fromJson.id, entity.id);
      expect(fromJson.name, entity.name);
    });
  });

  group('DebtTransaction', () {
    test('fromMap and toMap work correctly', () {
      final transaction = DebtTransaction(
        id: '456',
        entityId: '123',
        type: 'debt',
        amount: 100.0,
        note: 'ملاحظة',
        createdAt: '2024-01-01T00:00:00.000',
      );
      final map = transaction.toMap();
      final fromMap = DebtTransaction.fromMap(map);
      expect(fromMap.id, transaction.id);
      expect(fromMap.amount, transaction.amount);
      expect(fromMap.type, transaction.type);
      expect(fromMap.note, transaction.note);
    });

    test('fromJson and toJson work correctly', () {
      final transaction = DebtTransaction(
        id: '789',
        entityId: '123',
        type: 'payment',
        amount: 50.0,
        note: null,
        createdAt: '2024-01-01T00:00:00.000',
      );
      final json = transaction.toJson();
      final fromJson = DebtTransaction.fromJson(json);
      expect(fromJson.id, transaction.id);
      expect(fromJson.amount, transaction.amount);
      expect(fromJson.type, transaction.type);
      expect(fromJson.note, isNull);
    });
  });
}
