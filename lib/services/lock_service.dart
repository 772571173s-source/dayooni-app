import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart' show AndroidAuthMessages;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LockService extends ChangeNotifier {
  static final LockService instance = LockService._internal();
  LockService._internal();

  final _secure = const FlutterSecureStorage();
  final _auth = LocalAuthentication();

  static const _pinKey = 'app_pin';
  static const _lockEnabledKey = 'lock_enabled';
  static const _biometricEnabledKey = 'biometric_enabled';

  bool _lockEnabled = false;
  bool _biometricEnabled = false;
  bool _ready = false;

  bool get lockEnabled => _lockEnabled;
  bool get biometricEnabled => _biometricEnabled;
  bool get ready => _ready;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _lockEnabled = prefs.getBool(_lockEnabledKey) ?? false;
    _biometricEnabled = prefs.getBool(_biometricEnabledKey) ?? false;
    _ready = true;
    notifyListeners();
  }

  Future<void> setLockEnabled(bool value) async {
    _lockEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_lockEnabledKey, value);
    notifyListeners();
  }

  Future<void> setBiometricEnabled(bool value) async {
    _biometricEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_biometricEnabledKey, value);
    notifyListeners();
  }

  Future<bool> hasPin() async {
    final pin = await _secure.read(key: _pinKey);
    return pin != null && pin.isNotEmpty;
  }

  Future<void> savePin(String pin) async {
    await _secure.write(key: _pinKey, value: pin);
  }

  Future<bool> verifyPin(String pin) async {
    final stored = await _secure.read(key: _pinKey);
    return stored == pin;
  }

  Future<void> clearPin() async {
    await _secure.delete(key: _pinKey);
  }

  Future<bool> canCheckBiometrics() async {
    try {
      return await _auth.canCheckBiometrics;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isBiometricAvailable() async {
    try {
      final supported = await _auth.isDeviceSupported();
      if (supported) return true;
      return await _auth.canCheckBiometrics;
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticateWithBiometrics() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'استخدم بصمتك لفتح التطبيق',
        options: AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
        ),
        authMessages: const [
          AndroidAuthMessages(
            signInTitle: 'ديوني',
            biometricHint: 'استخدم البصمة أو قفل الهاتف',
            cancelButton: 'إلغاء',
          ),
        ],
      );
    } on PlatformException catch (e) {
      debugPrint('========== BIOMETRIC AUTH FAILED ==========');
      debugPrint('error code   : ${e.code}');
      debugPrint('error message: ${e.message}');
      await debugBiometricStatus();
      return false;
    } catch (e) {
      debugPrint('========== BIOMETRIC AUTH FAILED ==========');
      debugPrint('error: $e');
      await debugBiometricStatus();
      return false;
    }
  }

  Future<void> debugBiometricStatus() async {
    try {
      final supported = await _auth.isDeviceSupported();
      final checkBio = await _auth.canCheckBiometrics;
      final types = await _auth.getAvailableBiometrics();
      debugPrint('isDeviceSupported  : $supported');
      debugPrint('canCheckBiometrics  : $checkBio');
      debugPrint('availableBiometrics : $types');
      debugPrint('============================================');
    } catch (e) {
      debugPrint('debugBiometricStatus error: $e');
    }
  }
}
