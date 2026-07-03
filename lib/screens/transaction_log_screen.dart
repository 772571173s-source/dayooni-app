import 'package:flutter/material.dart';
import '../models/debt_transaction.dart';
import '../services/database_service.dart';
import '../services/widget_service.dart';
import '../widgets/transaction_tile.dart';

class TransactionLogScreen extends StatefulWidget {
  final String entityId;
  final String entityName;

  const TransactionLogScreen({
    super.key,
    required this.entityId,
    required this.entityName,
  });

  @override
  State<TransactionLogScreen> createState() => _TransactionLogScreenState();
}

class _TransactionLogScreenState extends State<TransactionLogScreen> {
  final _db = DatabaseService();
  List<DebtTransaction> _transactions = [];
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
      _transactions = transactions;
      _balance = balance;
      _totalDebts = debts;
      _totalPayments = payments;
      _loading = false;
    });
  }

  Future<void> _clearTransactions() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تأكيد مسح السجل'),
          content: const Text(
            'سيتم حذف جميع عمليات هذه الجهة، وسيصبح رصيدها صفرًا. هل تريد المتابعة؟',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Color(0xFFEF4444),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('مسح'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      await _db.deleteTransactionsForEntity(widget.entityId);
      WidgetService.updateWidget();
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم مسح سجل العمليات')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isSettled = _balance <= 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'سجل العمليات',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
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
                          child: _buildHeader(theme, isSettled)),
                      if (_transactions.isNotEmpty)
                        SliverToBoxAdapter(child: _buildClearButton()),
                      if (_transactions.isEmpty)
                        SliverFillRemaining(child: _buildEmptyState())
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (ctx, i) {
                                final isLast =
                                    i == _transactions.length - 1;
                                return TransactionTile(
                                  transaction: _transactions[i],
                                  isLast: isLast,
                                );
                              },
                              childCount: _transactions.length,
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

  Widget _buildHeader(ThemeData theme, bool isSettled) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: theme.cardTheme.color,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.entityName,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_balance.toStringAsFixed(0)} ريال',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: isSettled
                          ? const Color(0xFF22C55E)
                          : const Color(0xFFEF4444),
                    ),
                  ),
                  Text(
                    'الرصيد الحالي',
                    style: TextStyle(
                      fontSize: 13,
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: 0.5),
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'إجمالي الدين: ${_totalDebts.toStringAsFixed(0)}',
                  style: const TextStyle(
                    color: Color(0xFFEF4444),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'إجمالي السداد: ${_totalPayments.toStringAsFixed(0)}',
                  style: const TextStyle(
                    color: Color(0xFF22C55E),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClearButton() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _clearTransactions,
          icon: const Icon(Icons.delete_sweep_outlined, size: 20),
          label: const Text('مسح السجل'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFEF4444),
            side: const BorderSide(color: Color(0xFFEF4444)),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 64,
              color: cs.onSurface.withValues(alpha: 0.25),
            ),
            const SizedBox(height: 16),
            Text(
              'لا توجد عمليات بعد',
              style: TextStyle(
                color: cs.onSurface.withValues(alpha: 0.55),
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'سيظهر سجل العمليات هنا',
              style: TextStyle(
                color: cs.onSurface.withValues(alpha: 0.4),
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
