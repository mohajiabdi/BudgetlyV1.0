import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/auth_scaffold.dart';
import '../../core/widgets/auth_text_field.dart';
import '../../core/widgets/gradient_button.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final emailCtrl = TextEditingController();

  String? emailErr;
  bool loading = false;

  bool _isValidEmail(String v) =>
      v.contains('@') && v.contains('.') && v.length >= 6;

  @override
  void dispose() {
    emailCtrl.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _submit() async {
    if (loading) return;

    final email = emailCtrl.text.trim();

    // 1️⃣ Validate input
    setState(() {
      emailErr = email.isEmpty
          ? "Please enter your email"
          : (!_isValidEmail(email) ? "Enter a valid email" : null);
    });

    if (emailErr != null) return;

    setState(() => loading = true);

    try {
      // 2️⃣ ActionCodeSettings (IMPORTANT)
      final actionCodeSettings = ActionCodeSettings(
        url: 'https://budgetly-1e0b3.firebaseapp.com',
        handleCodeInApp: false,
      );

      // 3️⃣ Send reset email
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: email,
        actionCodeSettings: actionCodeSettings,
      );

      // 4️⃣ Success message (security-safe)
      _toast("If the email exists, a reset link was sent.");
      emailCtrl.clear();
    } on FirebaseAuthException catch (e) {
      // 5️⃣ TEMP debug message (remove later if you want)
      _toast("Reset error: ${e.code}");
    } catch (_) {
      _toast("Something went wrong. Try again.");
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Reset Password",
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              "Enter your email and we’ll send a reset link.",
              style: TextStyle(fontSize: 14, color: AppColors.textMuted),
            ),
            const SizedBox(height: 28),

            AuthTextField(
              label: "Email",
              hint: "Enter your email",
              controller: emailCtrl,
              keyboardType: TextInputType.emailAddress,
              prefixIcon: const Icon(Icons.email_outlined),
              errorText: emailErr,
            ),

            const SizedBox(height: 18),

            GradientButton(
              text: "Send Reset Link",
              onPressed: loading ? null : _submit,
              loading: loading,
            ),

            const SizedBox(height: 10),
            TextButton(
              onPressed: loading ? null : () => Navigator.pop(context),
              child: Text(
                "Back",
                style: TextStyle(
                  color: AppColors.purple,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
