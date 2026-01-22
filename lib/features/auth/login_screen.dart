import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/auth_scaffold.dart';
import '../../core/widgets/auth_text_field.dart';
import '../../core/widgets/gradient_button.dart';
import 'reset_password_screen.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();

  bool showPass = false;
  bool loading = false;

  String? emailErr;
  String? passErr;

  @override
  void dispose() {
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

    FocusScope.of(context).unfocus(); // ✅ closes keyboard & autofill overlay
    await Future.delayed(const Duration(milliseconds: 100));

    final email = emailCtrl.text.trim();
    final pass = passCtrl.text;

    setState(() {
      emailErr = email.isEmpty
          ? "Please enter your email"
          : (!_isValidEmail(email) ? "Enter a valid email" : null);
      passErr = pass.isEmpty ? "Please enter your password" : null;
    });

    if (emailErr != null || passErr != null) return;

    setState(() => loading = true);

    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: pass,
      );

      emailCtrl.clear();
      passCtrl.clear();
    } on FirebaseAuthException catch (e) {
      // ✅ Friendly user messages
      final msg = switch (e.code) {
        // most common in recent Firebase
        'invalid-credential' => 'Incorrect email or password.',
        // older codes / sometimes still returned
        'user-not-found' => 'Incorrect email or password.',
        'wrong-password' => 'Incorrect email or password.',
        'invalid-email' => 'Please enter a valid email address.',
        'user-disabled' => 'This account has been disabled.',
        'network-request-failed' => 'Network error. Check your connection.',
        'too-many-requests' => 'Too many attempts. Try again later.',
        _ => 'Login failed. Please try again.',
      };

      _toast(msg);
    } catch (_) {
      _toast("Login failed. Please try again.");
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ✅ Logo (100x100, no background)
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
                "Welcome Back",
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
                "Sign in to continue tracking your expenses",
                style: TextStyle(fontSize: 14, color: AppColors.textMuted),
              ),
            ),

            const SizedBox(height: 26),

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
              hint: "Enter your password",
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

            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: loading
                    ? null
                    : () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ResetPasswordScreen(),
                          ),
                        );
                      },
                child: Text(
                  "Forgot Password?",
                  style: TextStyle(
                    color: AppColors.purple,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 8),

            GradientButton(
              text: "Sign In",
              onPressed: loading ? null : _submit,
              loading: loading,
            ),

            const SizedBox(height: 18),
            Center(
              child: Wrap(
                alignment: WrapAlignment.center,
                children: [
                  const Text(
                    "Don't have an account? ",
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                  GestureDetector(
                    onTap: loading
                        ? null
                        : () {
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const SignupScreen(),
                              ),
                            );
                          },
                    child: Text(
                      "Sign Up",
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
