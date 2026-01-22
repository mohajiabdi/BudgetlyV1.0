import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/gradient_header.dart';
import '../../services/security_service.dart';

class PrivacySecurityScreen extends StatefulWidget {
  const PrivacySecurityScreen({super.key});

  @override
  State<PrivacySecurityScreen> createState() => _PrivacySecurityScreenState();
}

class _PrivacySecurityScreenState extends State<PrivacySecurityScreen> {
  bool appLockEnabled = false;
  bool blockScreenshots = true;

  static const _kLock = "sec_app_lock";
  static const _kNoShot = "sec_no_screenshot";

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    setState(() {
      appLockEnabled = p.getBool(_kLock) ?? false;
      blockScreenshots = p.getBool(_kNoShot) ?? true;
    });

    // apply screenshot rule immediately
    await SecurityService.setSecureScreens(blockScreenshots);
  }

  Future<void> _save(String key, bool val) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(key, val);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          GradientHeader(
            title: "Privacy & Security",
            leading: HeaderLeading.back,
            onProfile: () {},
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.20),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Text(
                "Protect your data with app lock and screenshot blocking.",
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _card(
              child: Column(
                children: [
                  SwitchListTile(
                    value: appLockEnabled,
                    onChanged: (v) async {
                      setState(() => appLockEnabled = v);
                      await _save(_kLock, v);
                      await SecurityService.setAppLockEnabled(v);
                    },
                    title: const Text(
                      "App Lock",
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                    subtitle: const Text(
                      "Lock when you leave the app. Unlock with fingerprint/device lock.",
                    ),
                  ),
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: Color(0xFFF1F5F9),
                  ),
                  SwitchListTile(
                    value: blockScreenshots,
                    onChanged: (v) async {
                      setState(() => blockScreenshots = v);
                      await _save(_kNoShot, v);
                      await SecurityService.setSecureScreens(v);
                    },
                    title: const Text(
                      "Block screenshots & recording",
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                    subtitle: const Text(
                      "Prevents screenshots on Android (FLAG_SECURE).",
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 22),
        ],
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 16,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}
