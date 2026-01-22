import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/security_service.dart';

class LockGate extends StatefulWidget {
  final Widget child;
  const LockGate({super.key, required this.child});

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  bool locked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    // Only lock if user is logged in
    if (FirebaseAuth.instance.currentUser == null) return;

    final enabled = await SecurityService.isAppLockEnabled();
    if (!enabled) return;

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      if (mounted) setState(() => locked = true);
    }
  }

  Future<void> _unlock() async {
    final ok = await SecurityService.authenticate();
    if (ok && mounted) setState(() => locked = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!locked) return widget.child;

    return Scaffold(
      body: Center(
        child: ElevatedButton(onPressed: _unlock, child: const Text("Unlock")),
      ),
    );
  }
}
