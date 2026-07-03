import 'package:flutter/material.dart';
import '../services/lock_service.dart';

enum LockMode { unlock, create, change }

class LockScreen extends StatefulWidget {
  final LockMode mode;
  final VoidCallback? onUnlock;
  final VoidCallback? onPinSet;

  const LockScreen({
    super.key,
    this.mode = LockMode.unlock,
    this.onUnlock,
    this.onPinSet,
  });

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final _lock = LockService.instance;
  String _pin = '';
  String? _newPin;
  int _step = 1;
  String? _error;
  bool _biometricAvailable = false;

  @override
  void initState() {
    super.initState();
    _checkBiometric();
  }

  Future<void> _checkBiometric() async {
    final avail = await _lock.isBiometricAvailable();
    if (mounted) setState(() => _biometricAvailable = avail);
  }

  String get _title {
    if (widget.mode == LockMode.unlock) return 'أدخل رمز الحماية';
    if (widget.mode == LockMode.create) {
      return _step == 1 ? 'إنشاء رمز الحماية' : 'تأكيد رمز الحماية';
    }
    if (_step == 1) return 'أدخل الرمز الحالي';
    if (_step == 2) return 'أدخل الرمز الجديد';
    return 'تأكيد الرمز الجديد';
  }

  void _onDigit(String digit) {
    if (_pin.length >= 4) return;
    setState(() {
      _error = null;
      _pin += digit;
    });
    if (_pin.length == 4) _onPinComplete();
  }

  void _onDelete() {
    if (_pin.isEmpty) return;
    setState(() {
      _error = null;
      _pin = _pin.substring(0, _pin.length - 1);
    });
  }

  Future<void> _onPinComplete() async {
    if (widget.mode == LockMode.unlock) {
      final valid = await _lock.verifyPin(_pin);
      if (valid) {
        widget.onUnlock?.call();
      } else {
        setState(() {
          _error = 'رمز الحماية خطأ';
          _pin = '';
        });
      }
      return;
    }

    if (widget.mode == LockMode.create) {
      if (_step == 1) {
        setState(() {
          _newPin = _pin;
          _pin = '';
          _step = 2;
        });
      } else {
        if (_pin == _newPin) {
          await _lock.savePin(_pin);
          await _lock.setLockEnabled(true);
          widget.onPinSet?.call();
          widget.onUnlock?.call();
        } else {
          setState(() {
            _error = 'الرمز غير متطابق';
            _pin = '';
            _step = 1;
            _newPin = null;
          });
        }
      }
      return;
    }

    if (widget.mode == LockMode.change) {
      if (_step == 1) {
        final valid = await _lock.verifyPin(_pin);
        if (valid) {
          setState(() {
            _pin = '';
            _step = 2;
          });
        } else {
          setState(() {
            _error = 'الرمز الحالي خطأ';
            _pin = '';
          });
        }
      } else if (_step == 2) {
        setState(() {
          _newPin = _pin;
          _pin = '';
          _step = 3;
        });
      } else {
        if (_pin == _newPin) {
          await _lock.savePin(_pin);
          if (mounted) {
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('تم تغيير رمز الحماية')),
            );
          }
        } else {
          setState(() {
            _error = 'الرمز غير متطابق';
            _pin = '';
            _step = 2;
            _newPin = null;
          });
        }
      }
    }
  }

  Future<void> _onBiometric() async {
    final success = await _lock.authenticateWithBiometrics();
    if (success) {
      widget.onUnlock?.call();
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('فشل التعرف على البصمة')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isUnlock = widget.mode == LockMode.unlock;

    return PopScope(
      canPop: !isUnlock,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 2),
              Text(
                'ديوني',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: cs.primary,
                ),
              ),
              const SizedBox(height: 32),
              Text(
                _title,
                style: TextStyle(
                  fontSize: 16,
                  color: cs.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 24),
              _buildDots(cs),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: Color(0xFFEF4444),
                    fontSize: 14,
                  ),
                ),
              ],
              const Spacer(flex: 2),
              _buildNumberPad(cs),
              if (isUnlock && _lock.biometricEnabled && _biometricAvailable)
                Padding(
                  padding: const EdgeInsets.only(top: 16, bottom: 32),
                  child: IconButton(
                    iconSize: 40,
                    icon: const Icon(Icons.fingerprint),
                    color: cs.primary,
                    onPressed: _onBiometric,
                  ),
                )
              else
                const SizedBox(height: 72),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDots(ColorScheme cs) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(4, (i) {
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 8),
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < _pin.length
                  ? cs.primary
                  : cs.onSurface.withValues(alpha: 0.15),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildNumberPad(ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        children: [
          _buildRow(cs, ['1', '2', '3']),
          const SizedBox(height: 12),
          _buildRow(cs, ['4', '5', '6']),
          const SizedBox(height: 12),
          _buildRow(cs, ['7', '8', '9']),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(child: SizedBox()),
              Expanded(child: _buildDigitButton(cs, '0')),
              Expanded(
                child: IconButton(
                  icon: const Icon(Icons.backspace_outlined),
                  iconSize: 28,
                  color: cs.onSurface.withValues(alpha: 0.6),
                  onPressed: _onDelete,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRow(ColorScheme cs, List<String> digits) {
    return Row(
      children: digits
          .map((d) => Expanded(child: _buildDigitButton(cs, d)))
          .toList(),
    );
  }

  Widget _buildDigitButton(ColorScheme cs, String digit) {
    return SizedBox(
      height: 64,
      child: TextButton(
        onPressed: () => _onDigit(digit),
        style: TextButton.styleFrom(
          shape: const CircleBorder(),
          foregroundColor: cs.onSurface,
          textStyle: const TextStyle(fontSize: 28, fontWeight: FontWeight.w500),
        ),
        child: Text(digit),
      ),
    );
  }
}
