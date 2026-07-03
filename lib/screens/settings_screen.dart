import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import '../services/database_service.dart';
import '../services/backup_service.dart';
import '../services/theme_notifier.dart';
import '../services/lock_service.dart';
import '../services/widget_service.dart';
import 'lock_screen.dart';
import 'import_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _db = DatabaseService();
  final _backupService = BackupService();
  final _lock = LockService.instance;
  bool _exporting = false;
  bool _exportingDb = false;
  bool _biometricAvailable = false;

  @override
  void initState() {
    super.initState();
    _refreshLockState();
  }

  Future<void> _refreshLockState() async {
    final avail = await _lock.isBiometricAvailable();
    if (mounted) {
      setState(() {
        _biometricAvailable = avail;
      });
    }
  }

  Future<void> _toggleLock(bool value) async {
    if (value) {
      final hasPin = await _lock.hasPin();
      if (!hasPin) {
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const LockScreen(
              mode: LockMode.create,
            ),
          ),
        );
        await _refreshLockState();
        return;
      }
      await _lock.setLockEnabled(true);
      await _refreshLockState();
    } else {
      await _lock.setLockEnabled(false);
      await _refreshLockState();
    }
  }

  Future<void> _changePin() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const LockScreen(mode: LockMode.change),
      ),
    );
    await _refreshLockState();
  }

  Future<void> _toggleBiometric(bool value) async {
    if (value) {
      await _lock.debugBiometricStatus();
      final success = await _lock.authenticateWithBiometrics();
      if (!success) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('فشل التحقق من البصمة، تأكد من تسجيل بصمة في إعدادات الجهاز')),
          );
        }
        return;
      }
    }
    await _lock.setBiometricEnabled(value);
    await _refreshLockState();
  }

  Future<void> _exportBackup() async {
    setState(() => _exporting = true);
    try {
      final entities = await _db.getAllEntities();
      final transactions = await _db.getAllTransactions();

      if (entities.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('لا توجد بيانات للتصدير')),
          );
        }
        return;
      }

      final path = await _backupService.exportBackup(
        entities: entities,
        transactions: transactions,
      );
      await Share.shareXFiles(
        [XFile(path)],
        subject: 'ديوني - نسخة احتياطية',
        text: 'ديوني - نسخة احتياطية',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل التصدير: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _navigateToImport() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ImportScreen()),
    );
  }

  Future<void> _exportDatabase() async {
    setState(() => _exportingDb = true);
    try {
      final path = await _backupService.exportDatabase();
      await Share.shareXFiles(
        [XFile(path)],
        subject: 'ديوني - نسخة قاعدة البيانات',
        text: 'ديوني - نسخة قاعدة البيانات',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل التصدير: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exportingDb = false);
    }
  }

  Future<void> _importDatabase() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['db', 'sqlite'],
      allowMultiple: false,
    );

    if (result == null || result.files.isEmpty) return;
    final pickedPath = result.files.first.path;
    if (pickedPath == null) return;
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد الاستيراد'),
        content: const Text(
          'سيتم استبدال قاعدة البيانات الحالية بالكامل.\n'
          'لا يمكن التراجع عن هذه العملية.',
        ),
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
    );

    if (confirmed != true) return;

    try {
      await _backupService.importDatabase(pickedPath);
      WidgetService.updateWidget();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم استيراد قاعدة البيانات بنجاح'),
            backgroundColor: Color(0xFF16A34A),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'فشل الاستيراد: ${e.toString().replaceFirst('FormatException: ', '')}',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notifier = ThemeNotifier.instance;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'الإعدادات',
          style: theme.textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildSettingsCard(
            icon: Icons.dark_mode_outlined,
            iconColor: notifier.isDark
                ? const Color(0xFF38BDF8)
                : const Color(0xFF0F172A),
            title: 'الوضع الداكن',
            description:
                'تفعيل الوضع الداكن لتجربة مريحة للعين في الإضاءة المنخفضة.',
            trailing: Switch(
              value: notifier.isDark,
              activeThumbColor: const Color(0xFF38BDF8),
              onChanged: (_) async {
                await notifier.toggle();
              },
            ),
          ),
          const SizedBox(height: 12),
          _buildSettingsCard(
            icon: Icons.lock_outline,
            iconColor: _lock.lockEnabled
                ? const Color(0xFF22C55E)
                : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
            title: 'قفل التطبيق',
            description: 'تفعيل رمز حماية لحماية بياناتك.',
            trailing: Switch(
              value: _lock.lockEnabled,
              activeThumbColor: const Color(0xFF22C55E),
              onChanged: _toggleLock,
            ),
          ),
          if (_lock.lockEnabled) ...[
            const SizedBox(height: 12),
            _buildSettingsCard(
              icon: Icons.lock_reset,
              iconColor: Theme.of(context).colorScheme.primary,
              title: 'تغيير رمز PIN',
              description: 'تغيير رمز الحماية المكون من 4 أرقام.',
              trailing: FilledButton.tonalIcon(
                onPressed: _changePin,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('تغيير'),
              ),
            ),
            if (_biometricAvailable) ...[
              const SizedBox(height: 12),
              _buildSettingsCard(
                icon: Icons.fingerprint,
                iconColor: _lock.biometricEnabled
                    ? const Color(0xFF22C55E)
                    : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                title: 'بصمة الإصبع',
                description: 'استخدم بصمتك لفتح التطبيق بدلًا من رمز PIN.',
                trailing: Switch(
                  value: _lock.biometricEnabled,
                  activeThumbColor: const Color(0xFF22C55E),
                  onChanged: _toggleBiometric,
                ),
              ),
            ],
          ],
          const SizedBox(height: 12),
          _buildSettingsCard(
            icon: Icons.backup_outlined,
            iconColor: Theme.of(context).colorScheme.primary,
            title: 'تصدير نسخة احتياطية',
            description: 'تصدير جميع بياناتك إلى ملف JSON لحفظها احتياطيًا.',
            trailing: FilledButton.icon(
              onPressed: _exporting ? null : _exportBackup,
              icon: _exporting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.file_upload_outlined, size: 18),
              label: Text(_exporting ? 'جاري...' : 'تصدير'),
              style: FilledButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _buildSettingsCard(
            icon: Icons.file_download_outlined,
            iconColor: const Color(0xFF22C55E),
            title: 'استيراد من نص',
            description:
                'انسخ محتوى ملف النسخة الاحتياطية والصقه في شاشة الاستيراد.',
            trailing: OutlinedButton.icon(
              onPressed: _navigateToImport,
              icon: const Icon(Icons.file_download_outlined, size: 18),
              label: const Text('استيراد'),
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _buildSettingsCard(
            icon: Icons.storage_outlined,
            iconColor: Theme.of(context).colorScheme.primary,
            title: 'تصدير قاعدة البيانات',
            description: 'تصدير نسخة كاملة من قاعدة البيانات (ملف .db).',
            trailing: FilledButton.icon(
              onPressed: _exportingDb ? null : _exportDatabase,
              icon: _exportingDb
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.file_upload_outlined, size: 18),
              label: Text(_exportingDb ? 'جاري...' : 'تصدير'),
              style: FilledButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _buildSettingsCard(
            icon: Icons.folder_open_outlined,
            iconColor: const Color(0xFF22C55E),
            title: 'استيراد قاعدة البيانات',
            description:
                'اختر ملف .db أو .sqlite لاستبدال قاعدة البيانات الحالية.',
            trailing: OutlinedButton.icon(
              onPressed: _importDatabase,
              icon: const Icon(Icons.folder_open_outlined, size: 18),
              label: const Text('استيراد'),
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
            ),
          ),
          const SizedBox(height: 24),
          _buildAboutCard(),
        ],
      ),
    );
  }

  Widget _buildAboutCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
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
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.engineering_outlined,
              color: Colors.white,
              size: 32,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'تم تصميم البرنامج من قبل',
            style: TextStyle(
              color: Colors.white,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'علي',
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'تطبيق ديوني لإدارة الديون الشخصية بسهولة وخصوصية.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 13,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String description,
    required Widget trailing,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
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
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.55),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          trailing,
        ],
      ),
    );
  }
}
