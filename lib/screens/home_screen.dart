import 'package:flutter/material.dart';
import '../models/debt_entity.dart';
import '../services/database_service.dart';
import '../widgets/debt_card.dart';
import 'entity_details_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _db = DatabaseService();
  final _searchController = TextEditingController();
  List<DebtEntity> _entities = [];
  Map<String, double> _balances = {};
  double _totalDebts = 0;
  int _settledCount = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final entities = await _db.getEntities();
    final balances = await _db.getAllBalances();
    final total = await _db.getTotalDebts();

    int settled = 0;
    for (final e in entities) {
      if ((balances[e.id] ?? 0) <= 0) settled++;
    }

    setState(() {
      _entities = entities;
      _balances = balances;
      _totalDebts = total;
      _settledCount = settled;
      _loading = false;
    });
  }

  List<DebtEntity> get _filteredEntities {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return _entities;
    return _entities
        .where((e) => e.name.toLowerCase().contains(query))
        .toList();
  }

  Future<void> _addEntity() async {
    final nameController = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('إضافة جهة'),
          content: TextField(
            controller: nameController,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'اسم الجهة',
              hintText: 'مثال: بقالة، صيدلية',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                final name = nameController.text.trim();
                if (name.isEmpty) return;
                Navigator.pop(ctx, name);
              },
              child: const Text('إضافة'),
            ),
          ],
        ),
      ),
    );

    if (result != null && result.isNotEmpty) {
      await _db.addEntity(result.trim());
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمت إضافة الجهة بنجاح')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredEntities;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'ديوني',
          style: theme.textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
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
                  SliverToBoxAdapter(child: _buildStatsCard()),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: 'بحث عن جهة...',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon:
                              _searchController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() {});
                                      },
                                    )
                                  : null,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ),
                  if (filtered.isEmpty)
                    SliverFillRemaining(child: _buildEmptyState())
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (ctx, i) {
                            final entity = filtered[i];
                            final balance = _balances[entity.id] ?? 0;
                            return DebtCard(
                              entity: entity,
                              balance: balance,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => EntityDetailsScreen(
                                      entityId: entity.id,
                                      entityName: entity.name,
                                    ),
                                  ),
                                ).then((_) => _loadData());
                              },
                            );
                          },
                          childCount: filtered.length,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addEntity,
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('إضافة جهة'),
      ),
    );
  }

  Widget _buildStatsCard() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(alpha: 0.3),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.account_balance_wallet_outlined,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'إجمالي الديون',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 15,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: Text(
                '${_totalDebts.toStringAsFixed(0)} ريال',
                key: ValueKey(_totalDebts),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                _buildStatChip(
                  icon: Icons.people_outline,
                  label: 'جهات',
                  value: '${_entities.length}',
                ),
                const SizedBox(width: 12),
                _buildStatChip(
                  icon: Icons.check_circle_outline,
                  label: 'مسددة',
                  value: '$_settledCount',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatChip({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 6),
            Text(
              '$value $label',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.people_outline,
            size: 64,
            color: cs.onSurface.withValues(alpha: 0.25),
          ),
          const SizedBox(height: 16),
          Text(
            _searchController.text.isNotEmpty
                ? 'لا توجد نتائج'
                : 'لا توجد جهات بعد',
            style: TextStyle(
              color: cs.onSurface.withValues(alpha: 0.55),
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (_searchController.text.isEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'أضف جهة جديدة للبدء',
              style: TextStyle(
                color: cs.onSurface.withValues(alpha: 0.4),
                fontSize: 14,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
