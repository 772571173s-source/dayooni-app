import 'package:flutter/material.dart';
import '../services/database_service.dart';
import '../services/widget_service.dart';
import 'transaction_log_screen.dart';

class EntityDetailsScreen extends StatefulWidget {
  final String entityId;
  final String entityName;

  const EntityDetailsScreen({
    super.key,
    required this.entityId,
    required this.entityName,
  });

  @override
  State<EntityDetailsScreen> createState() => _EntityDetailsScreenState();
}

class _EntityDetailsScreenState extends State<EntityDetailsScreen> {
  final _db = DatabaseService();
  double _balance = 0;
  double _totalDebts = 0;
  double _totalPayments = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final transactions = await _db.getTransactions(widget.entityId);
    final balance = await _db.getBalance(widget.entityId);

    double debts = 0;
    double payments = 0;
    for (final t in transactions) {
      if (t.type == 'debt') {
        debts += t.amount;
      } else {
        payments += t.amount;
      }
    }

    setState(() {
      _balance = balance;
      _totalDebts = debts;
      _totalPayments = payments;
      _loading = false;
    });
  }

  Future<void> _addDebt() async {
    final result = await _showAmountDialog('إضافة دين', 'debt');
    if (result != null) {
      await _db.addTransaction(
        entityId: widget.entityId,
        type: 'debt',
        amount: result.$1,
        note: result.$2,
      );
      WidgetService.updateWidget();
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمت إضافة الدين بنجاح')),
        );
      }
    }
  }

  Future<void> _addPayment() async {
    if (_balance <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لا يوجد رصيد مستحق للسداد')),
      );
      return;
    }

    final result = await _showAmountDialog('تسجيل سداد', 'payment',
        maxAmount: _balance);
    if (result != null) {
      if (result.$1 > _balance) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('مبلغ السداد أكبر من الرصيد المتبقي')),
          );
        }
        return;
      }
      await _db.addTransaction(
        entityId: widget.entityId,
        type: 'payment',
        amount: result.$1,
        note: result.$2,
      );
      WidgetService.updateWidget();
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تسجيل السداد بنجاح')),
        );
      }
    }
  }

  Future<void> _clearAllDebt() async {
    if (_balance <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الرصيد بالفعل صفر')),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تأكيد'),
          content: Text(
              'سيتم تسجيل سداد كامل بمبلغ $_balance ريال. هل تريد المتابعة؟'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('تأكيد'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      await _db.addTransaction(
        entityId: widget.entityId,
        type: 'payment',
        amount: _balance,
        note: 'سداد كامل',
      );
      WidgetService.updateWidget();
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تسديد كامل المبلغ')),
        );
      }
    }
  }

  Future<void> _deleteEntity() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تأكيد الحذف'),
          content: Text(
              'هل أنت متأكد من حذف "${widget.entityName}" وجميع العمليات المرتبطة بها؟'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFEF4444)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حذف'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      await _db.deleteEntity(widget.entityId);
      WidgetService.updateWidget();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حذف الجهة بنجاح')),
        );
        Navigator.pop(context);
      }
    }
  }

  Future<(double, String?)?> _showAmountDialog(String title, String type,
      {double? maxAmount}) async {
    final amountController = TextEditingController();
    final noteController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final chipColor = type == 'debt'
        ? const Color(0xFFEF4444)
        : const Color(0xFF22C55E);
    const quickAmounts = [50.0, 100.0, 200.0, 300.0, 500.0, 1000.0];

    final result = await showDialog<(double, String?)>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(title),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: amountController,
                    keyboardType: TextInputType.number,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'المبلغ',
                      hintText: 'أدخل المبلغ',
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'المبلغ مطلوب';
                      final amount = double.tryParse(v);
                      if (amount == null || amount <= 0) {
                        return 'المبلغ يجب أن يكون أكبر من صفر';
                      }
                      if (maxAmount != null && amount > maxAmount) {
                        return 'المبلغ يتجاوز الرصيد المتبقي ($maxAmount ريال)';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: quickAmounts.map((amount) {
                      final selected =
                          amountController.text == amount.toStringAsFixed(0);
                      return ChoiceChip(
                        label: Text(
                          amount.toStringAsFixed(0),
                          style: TextStyle(
                            fontSize: 13,
                            color: selected ? chipColor : null,
                          ),
                        ),
                        selected: selected,
                        visualDensity: VisualDensity.compact,
                        selectedColor: chipColor.withValues(alpha: 0.15),
                        backgroundColor: chipColor.withValues(alpha: 0.05),
                        side: BorderSide.none,
                        onSelected: (_) {
                          amountController.text = amount.toStringAsFixed(0);
                          amountController.selection = TextSelection.fromPosition(
                            TextPosition(
                                offset: amountController.text.length),
                          );
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: noteController,
                    decoration: const InputDecoration(
                      labelText: 'ملاحظة (اختياري)',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  final amount = double.parse(amountController.text.trim());
                  final note = noteController.text.trim();
                  Navigator.pop(ctx, (amount, note.isEmpty ? null : note));
                }
              },
              child: Text(type == 'debt' ? 'إضافة' : 'تسجيل'),
            ),
          ],
        ),
      ),
    );

    return result;
  }

  @override
  Widget build(BuildContext context) {
    final isSettled = _balance <= 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.entityName),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            color: const Color(0xFFEF4444),
            onPressed: _deleteEntity,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 800),
                  child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: _buildHeaderCard(isSettled),
                  ),
                  SliverToBoxAdapter(
                    child: _buildActionButtons(),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 80),
                      child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => TransactionLogScreen(
                                  entityId: widget.entityId,
                                  entityName: widget.entityName,
                                ),
                              ),
                            );
                            if (mounted) _loadData();
                          },
                          icon: const Icon(Icons.history, size: 20),
                          label: const Text('عرض سجل العمليات'),
                          style: OutlinedButton.styleFrom(
                            padding:
                                const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          ),
    );
  }

  Widget _buildHeaderCard(bool isSettled) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
              colors: isSettled
                  ? const [Color(0xFF22C55E), Color(0xFF16A34A)]
                  : const [Color(0xFFEF4444), Color(0xFFDC2626)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: (isSettled
                        ? const Color(0xFF22C55E)
                        : const Color(0xFFEF4444))
                    .withValues(alpha: 0.3),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              Text(
                widget.entityName,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: Text(
                  '${_balance.toStringAsFixed(0)} ريال',
                  key: ValueKey(_balance),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 40,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'الرصيد الحالي',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  _buildStatItem(
                    icon: Icons.arrow_upward,
                    label: 'إجمالي الدين',
                    amount: _totalDebts,
                  ),
                  Container(
                    width: 1,
                    height: 40,
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                  _buildStatItem(
                    icon: Icons.arrow_downward,
                    label: 'إجمالي السداد',
                    amount: _totalPayments,
                  ),
                ],
              ),
            ],
          ),
        ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required double amount,
  }) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: Colors.white.withValues(alpha: 0.9), size: 20),
          const SizedBox(height: 4),
          Text(
            '${amount.toStringAsFixed(0)} ريال',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.7),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _addDebt,
                  icon: const Icon(Icons.add_circle_outline, size: 20),
                  label: const Text('إضافة دين'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFEF4444),
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _addPayment,
                  icon: const Icon(Icons.check_circle_outline, size: 20),
                  label: const Text('تسديد'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF22C55E),
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          if (_balance > 0) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _clearAllDebt,
                icon: const Icon(Icons.done_all, size: 20),
                label: const Text('تم السداد كامل'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF22C55E),
                  side: const BorderSide(color: Color(0xFF22C55E)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

}
