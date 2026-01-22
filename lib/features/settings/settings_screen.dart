import 'package:budgetly/core/widgets/app_drawer.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:provider/provider.dart';
import '../../providers/nav_provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/gradient_header.dart';
import '../../core/theme/app_palette.dart';
import '../../providers/theme_provider.dart';

import 'profile_settings_screen.dart';
import 'privacy_security_screen.dart';
import 'notifications_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final scaffoldKey = GlobalKey<ScaffoldState>();

    return Scaffold(
      key: scaffoldKey,
      backgroundColor: AppColors.bg,
      drawer: AppDrawer(
        items: [
          DrawerItem(
            icon: Icons.home_rounded,
            title: "Dashboard",
            selected: false,
            onTap: () {
              Navigator.pop(context);
              context.read<NavProvider>().setIndex(0);
            },
          ),
          DrawerItem(
            icon: Icons.book_rounded,
            title: "Books",
            selected: false,
            onTap: () {
              Navigator.pop(context);
              context.read<NavProvider>().setIndex(1);
            },
          ),
          DrawerItem(
            icon: Icons.settings_rounded,
            title: "Settings",
            selected: true,
            onTap: () {
              Navigator.pop(context);
              context.read<NavProvider>().setIndex(3);
            },
          ),
        ],
        quickActions: [
          QuickActionItem(
            icon: Icons.bar_chart_rounded,
            iconBg: const Color(0xFFDCFCE7),
            iconColor: const Color(0xFF16A34A),
            title: "Reports",
            onTap: () {
              Navigator.pop(context);
              context.read<NavProvider>().setIndex(2);
            },
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          GradientHeader(
            title: "Settings",
            leading: HeaderLeading.menu,
            onLeading: () => scaffoldKey.currentState?.openDrawer(),
            onProfile: () {},
            child: _UserHeader(user: user),
          ),

          const SizedBox(height: 16),

          const _SectionTitle("ACCOUNT"),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _GroupCard(
              children: [
                _SettingRow(
                  iconBg: const Color(0xFFEDE9FE),
                  iconColor: AppColors.purple,
                  icon: Icons.person_rounded,
                  title: "Profile Settings",
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ProfileSettingsScreen(),
                      ),
                    );
                  },
                ),
                _divider(),
                _SettingRow(
                  iconBg: const Color(0xFFDBEAFE),
                  iconColor: const Color(0xFF2563EB),
                  icon: Icons.notifications_rounded,
                  title: "Notifications",
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const NotificationsScreen(),
                      ),
                    );
                  },
                ),
                _divider(),
                _SettingRow(
                  iconBg: const Color(0xFFDCFCE7),
                  iconColor: const Color(0xFF16A34A),
                  icon: Icons.lock_rounded,
                  title: "Privacy & Security",
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PrivacySecurityScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          const _SectionTitle("PREFERENCES"),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _GroupCard(
              children: [
                _SettingRow(
                  iconBg: const Color(0xFFFCE7F3),
                  iconColor: AppColors.pink,
                  icon: Icons.palette_rounded,
                  title: "Appearance",
                  onTap: () => _openAppearanceSheet(context),
                ),
                _divider(),
                _SettingRow(
                  iconBg: const Color(0xFFFFEDD5),
                  iconColor: const Color(0xFFEA580C),
                  icon: Icons.language_rounded,
                  title: "Language",
                  onTap: () => _comingSoon(context, "Language"),
                ),
                _divider(),
                _SettingRow(
                  iconBg: const Color(0xFFE0F2FE),
                  iconColor: const Color(0xFF0284C7),
                  icon: Icons.attach_money_rounded,
                  title: "Currency",
                  onTap: () => _comingSoon(context, "Currency"),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          const _SectionTitle("SUPPORT"),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _GroupCard(
              children: [
                _SettingRow(
                  iconBg: const Color(0xFFE0E7FF),
                  iconColor: const Color(0xFF4F46E5),
                  icon: Icons.help_center_rounded,
                  title: "Help Center",
                  onTap: () => _comingSoon(context, "Help Center"),
                ),
                _divider(),
                _SettingRow(
                  iconBg: const Color(0xFFF1F5F9),
                  iconColor: const Color(0xFF334155),
                  icon: Icons.info_rounded,
                  title: "About Budgetly",
                  onTap: () => _comingSoon(context, "About Budgetly"),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _LogoutCard(
              onLogout: () async {
                await FirebaseAuth.instance.signOut();
              },
            ),
          ),

          const SizedBox(height: 22),
        ],
      ),
    );
  }

  // ================= helpers =================

  static Widget _divider() =>
      const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9));

  static void _openAppearanceSheet(BuildContext context) {
    showModalBottomSheet(
      isScrollControlled: true,
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => const _AppearanceSheet(),
    );
  }

  static void _comingSoon(BuildContext context, String title) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
        content: const Text("Coming soon 🚀"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              "OK",
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }
}

// ================= sheets & widgets =================

class _AppearanceSheet extends StatelessWidget {
  const _AppearanceSheet();

  @override
  Widget build(BuildContext context) {
    final tp = context.watch<ThemeProvider>();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.45,
      maxChildSize: 0.95,
      builder: (context, scrollCtrl) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Column(
            children: [
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: const Color(0xFFE5E7EB),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 14),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "Appearance",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.builder(
                  controller: scrollCtrl,
                  itemCount: Palettes.all.length,
                  itemBuilder: (_, i) {
                    final p = Palettes.all[i];
                    final selected = tp.palette.key == p.key;

                    return InkWell(
                      onTap: () => context.read<ThemeProvider>().setPalette(p),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: selected
                              ? p.primary.withOpacity(0.08)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: selected ? p.primary : AppColors.border,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                gradient: p.gradient,
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                p.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            Icon(
                              selected
                                  ? Icons.check_circle_rounded
                                  : Icons.circle_outlined,
                              color: selected ? p.primary : AppColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: AppColors.gradient,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => Navigator.pop(context),
                      child: const Center(
                        child: Text(
                          "Done",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _UserHeader extends StatelessWidget {
  final User? user;
  const _UserHeader({required this.user});

  @override
  Widget build(BuildContext context) {
    final uid = user?.uid;

    if (uid == null) {
      return const _ProfileHeaderCard(name: "User", email: "No email");
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection("users")
          .doc(uid)
          .snapshots(),
      builder: (context, snap) {
        final data = snap.data?.data();
        final name = (data?["fullName"] as String?)?.trim().isNotEmpty == true
            ? (data!["fullName"] as String).trim()
            : (user?.displayName?.trim().isNotEmpty == true
                  ? user!.displayName!.trim()
                  : "User");

        final email = user?.email ?? (data?["email"] as String?) ?? "No email";

        return _ProfileHeaderCard(name: name, email: email);
      },
    );
  }
}

class _ProfileHeaderCard extends StatelessWidget {
  final String name;
  final String email;

  const _ProfileHeaderCard({required this.name, required this.email});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.20),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.25),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.person_rounded,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  email,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Text(
        text,
        style: const TextStyle(
          letterSpacing: 1.2,
          fontWeight: FontWeight.w900,
          color: AppColors.textMuted,
        ),
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  final List<Widget> children;
  const _GroupCard({required this.children});

  @override
  Widget build(BuildContext context) {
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
      child: Column(children: children),
    );
  }
}

class _SettingRow extends StatelessWidget {
  final Color iconBg;
  final Color iconColor;
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _SettingRow({
    required this.iconBg,
    required this.iconColor,
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: AppColors.textDark,
                ),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}

class _LogoutCard extends StatelessWidget {
  final VoidCallback onLogout;
  const _LogoutCard({required this.onLogout});

  @override
  Widget build(BuildContext context) {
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
      child: InkWell(
        onTap: onLogout,
        borderRadius: BorderRadius.circular(18),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          child: Row(
            children: [
              Icon(Icons.logout_rounded, color: Color(0xFFDC2626)),
              SizedBox(width: 12),
              Text(
                "Logout",
                style: TextStyle(
                  color: Color(0xFFDC2626),
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
