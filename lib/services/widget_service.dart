import 'package:flutter/services.dart';
import 'database_service.dart';

class WidgetService {
  static const _channel = MethodChannel('com.dayooni.dayooni_app/widget');

  static Future<void> updateWidget() async {
    try {
      final db = DatabaseService();
      final entities = await db.getAllEntities();
      final balances = await db.getAllBalances();
      final totalDebt = await db.getTotalDebts();

      final now = DateTime.now();
      final timeStr =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

      int activeCount = 0;
      for (final e in entities) {
        final bal = balances[e.id] ?? 0;
        if (bal > 0) activeCount++;
      }

      final data = <String, String>{
        'total_debt': totalDebt.toStringAsFixed(0),
        'debtor_count': activeCount.toString(),
        'last_updated': timeStr,
        'has_debts': (totalDebt > 0).toString(),
      };

      await _channel.invokeMethod<void>('updateWidget', data);
    } catch (_) {
    }
  }
}
