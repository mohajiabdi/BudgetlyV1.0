import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/auth_scaffold.dart';
import '../../core/widgets/auth_text_field.dart';
import '../../core/widgets/gradient_button.dart';
import 'login_screen.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final nameCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();

  bool showPass = false;
  bool loading = false;

  String? nameErr;
  String? emailErr;
  String? passErr;

  @override
  void dispose() {
    nameCtrl.dispose();
    emailCtrl.dispose();
    passCtrl.dispose();
    super.dispose();
  }

  bool _isValidEmail(String v) {
    final s = v.trim();
    return s.contains('@') && s.contains('.') && s.length >= 6;
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _submit() async {
    if (loading) return;

    final name = nameCtrl.text.trim();
    final email = emailCtrl.text.trim();
    final pass = passCtrl.text;

    // ✅ Validate first
    setState(() {
      nameErr = name.isEmpty ? "Please enter your name" : null;
      emailErr = email.isEmpty
          ? "Please enter your email"
          : (!_isValidEmail(email) ? "Enter a valid email" : null);
      passErr = pass.isEmpty
          ? "Please create a password"
          : (pass.length < 6 ? "Password must be at least 6 characters" : null);
    });

    if (nameErr != null || emailErr != null || passErr != null) return;

    setState(() => loading = true);

    try {
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: pass,
      );

      final uid = cred.user!.uid;

      // ✅ Create users/{uid} document
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'fullName': name,
        'email': email,
        'defaultCurrency': 'USD',
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // ✅ Clear inputs
      nameCtrl.clear();
      emailCtrl.clear();
      passCtrl.clear();

      // ✅ No navigation needed if your app listens to authStateChanges
      _toast("Account created successfully!");
    } on FirebaseAuthException catch (e) {
      // ✅ User-friendly messages (no coder text)
      final msg = switch (e.code) {
        'email-already-in-use' => 'This email is already registered.',
        'weak-password' => 'Password is too weak. Try a stronger one.',
        'invalid-email' => 'Please enter a valid email address.',
        'operation-not-allowed' =>
          'Email/Password sign-up is disabled in Firebase.',
        'network-request-failed' => 'Network error. Check your connection.',
        // sometimes returned in newer SDK flows
        'invalid-credential' => 'Could not create account. Check your details.',
        _ => 'Signup failed. Please try again.',
      };
      _toast(msg);
    } on FirebaseException {
      // Firestore write error (rules / permission / network)
      _toast("Account created, but profile save failed. Try again later.");
    } catch (_) {
      _toast("Signup failed. Please try again.");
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
            Center(
              child: SizedBox(
                width: 300,
                height: 200,
                child: Image.asset(
                  'assets/images/logo.png',
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Icon(
                    Icons.account_balance_wallet_rounded,
                    size: 200,
                    color: AppColors.purple,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 1),
            Center(
              child: const Text(
                "Create Account",
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: const Text(
                "Sign up to start managing your finances",
                style: TextStyle(fontSize: 14, color: AppColors.textMuted),
              ),
            ),

            const SizedBox(height: 26),

            AuthTextField(
              label: "Full Name",
              hint: "Enter your name",
              controller: nameCtrl,
              prefixIcon: const Icon(Icons.person_outline),
              errorText: nameErr,
            ),

            const SizedBox(height: 18),

            AuthTextField(
              label: "Email",
              hint: "Enter your email",
              controller: emailCtrl,
              keyboardType: TextInputType.emailAddress,
              prefixIcon: const Icon(Icons.email_outlined),
              errorText: emailErr,
            ),

            const SizedBox(height: 18),

            AuthTextField(
              label: "Password",
              hint: "Create a password",
              controller: passCtrl,
              obscure: !showPass,
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                onPressed: loading
                    ? null
                    : () => setState(() => showPass = !showPass),
                icon: Icon(
                  showPass
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              ),
              errorText: passErr,
            ),

            const SizedBox(height: 18),

            GradientButton(
              text: "Sign Up",
              onPressed: loading ? null : _submit,
              loading: loading,
            ),

            const SizedBox(height: 18),
            Center(
              child: Wrap(
                alignment: WrapAlignment.center,
                children: [
                  const Text(
                    "Already have an account? ",
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                  GestureDetector(
                    onTap: loading
                        ? null
                        : () {
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const LoginScreen(),
                              ),
                            );
                          },
                    child: Text(
                      "Sign In",
                      style: TextStyle(
                        color: AppColors.purple,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
