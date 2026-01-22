import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/gradient_header.dart';

class ProfileSettingsScreen extends StatefulWidget {
  const ProfileSettingsScreen({super.key});

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  final nameCtrl = TextEditingController();
  final newEmailCtrl = TextEditingController();
  final currentPassCtrl = TextEditingController();
  final newPassCtrl = TextEditingController();

  bool loading = false;

  @override
  void dispose() {
    nameCtrl.dispose();
    newEmailCtrl.dispose();
    currentPassCtrl.dispose();
    newPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadUser() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;
    final doc = await FirebaseFirestore.instance
        .collection("users")
        .doc(u.uid)
        .get();
    final fullName = (doc.data()?["fullName"] as String?) ?? "";
    nameCtrl.text = fullName.isNotEmpty ? fullName : (u.displayName ?? "");
    newEmailCtrl.text = u.email ?? "";
  }

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  void _toast(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _saveName() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;
    final name = nameCtrl.text.trim();
    if (name.isEmpty) return _toast("Enter your name");

    setState(() => loading = true);
    try {
      await FirebaseFirestore.instance.collection("users").doc(u.uid).set({
        "fullName": name,
      }, SetOptions(merge: true));
      await u.updateDisplayName(name);
      _toast("Name updated");
    } catch (e) {
      _toast("Failed: $e");
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _reauth(String currentPassword) async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null || u.email == null) return;
    final cred = EmailAuthProvider.credential(
      email: u.email!,
      password: currentPassword,
    );
    await u.reauthenticateWithCredential(cred);
  }

  Future<void> _changeEmail() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;

    final newEmail = newEmailCtrl.text.trim();
    final curPass = currentPassCtrl.text;

    if (newEmail.isEmpty) return _toast("Enter new email");
    if (curPass.isEmpty) return _toast("Enter current password");

    setState(() => loading = true);
    try {
      await _reauth(curPass);
      await u.updateEmail(newEmail);
      await FirebaseFirestore.instance.collection("users").doc(u.uid).set({
        "email": newEmail,
      }, SetOptions(merge: true));
      _toast("Email updated");
    } on FirebaseAuthException catch (e) {
      _toast(e.message ?? "Email update failed");
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _changePassword() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;

    final curPass = currentPassCtrl.text;
    final newPass = newPassCtrl.text;

    if (curPass.isEmpty) return _toast("Enter current password");
    if (newPass.length < 6)
      return _toast("New password must be at least 6 chars");

    setState(() => loading = true);
    try {
      await _reauth(curPass);
      await u.updatePassword(newPass);
      newPassCtrl.clear();
      _toast("Password updated");
    } on FirebaseAuthException catch (e) {
      _toast(e.message ?? "Password update failed");
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  InputDecoration _dec(String hint) => InputDecoration(
    hintText: hint,
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: AppColors.purple, width: 1.4),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          GradientHeader(
            title: "Profile Settings",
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
                "Update your profile details securely.",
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Full Name",
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: nameCtrl,
                    decoration: _dec("Enter your name"),
                  ),
                  const SizedBox(height: 12),
                  _primaryBtn(
                    text: "Save Name",
                    onTap: loading ? null : _saveName,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Change Email",
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: newEmailCtrl,
                    decoration: _dec("New email"),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: currentPassCtrl,
                    obscureText: true,
                    decoration: _dec("Current password (required)"),
                  ),
                  const SizedBox(height: 12),
                  _primaryBtn(
                    text: "Update Email",
                    onTap: loading ? null : _changeEmail,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Change Password",
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: newPassCtrl,
                    obscureText: true,
                    decoration: _dec("New password (min 6 chars)"),
                  ),
                  const SizedBox(height: 12),
                  _primaryBtn(
                    text: "Update Password",
                    onTap: loading ? null : _changePassword,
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
      padding: const EdgeInsets.all(14),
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

  Widget _primaryBtn({required String text, required VoidCallback? onTap}) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppColors.gradient,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Center(
              child: Text(
                text,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
