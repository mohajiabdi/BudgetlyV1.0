import 'package:flutter_windowmanager_plus/flutter_windowmanager_plus.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SecurityService {
  static const _kLock = "sec_app_lock";

  static Future<bool> isAppLockEnabled() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_kLock) ?? false;
  }

  static Future<void> setAppLockEnabled(bool v) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kLock, v);
  }

  // Android: blocks screenshots/recording (FLAG_SECURE)
  static Future<void> setSecureScreens(bool enabled) async {
    if (enabled) {
      await FlutterWindowManagerPlus.addFlags(
        FlutterWindowManagerPlus.FLAG_SECURE,
      );
    } else {
      await FlutterWindowManagerPlus.clearFlags(
        FlutterWindowManagerPlus.FLAG_SECURE,
      );
    }
  }

  static Future<bool> authenticate() async {
    final auth = LocalAuthentication();
    final can = await auth.canCheckBiometrics || await auth.isDeviceSupported();
    if (!can) return false;

    return auth.authenticate(
      localizedReason: 'Unlock Budgetly',
      options: const AuthenticationOptions(
        biometricOnly: false,
        stickyAuth: true,
      ),
    );
  }
}
