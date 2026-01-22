import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/gradient_header.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool monthlyReminder = true;
  bool paymentDueReminders = true;
  bool budgetAlerts = true;

  static const _kMonthly = "notif_monthly";
  static const _kDue = "notif_due";
  static const _kBudget = "notif_budget";

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    setState(() {
      monthlyReminder = p.getBool(_kMonthly) ?? true;
      paymentDueReminders = p.getBool(_kDue) ?? true;
      budgetAlerts = p.getBool(_kBudget) ?? true;
    });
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
            title: "Notifications",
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
                "Choose what reminders you want.",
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
                    value: monthlyReminder,
                    onChanged: (v) {
                      setState(() => monthlyReminder = v);
                      _save(_kMonthly, v);
                    },
                    title: const Text(
                      "Monthly summary reminder",
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                    subtitle: const Text("Get a reminder to review your month"),
                  ),
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: Color(0xFFF1F5F9),
                  ),
                  SwitchListTile(
                    value: paymentDueReminders,
                    onChanged: (v) {
                      setState(() => paymentDueReminders = v);
                      _save(_kDue, v);
                    },
                    title: const Text(
                      "Recurring payment due",
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                    subtitle: const Text(
                      "Remind when members are unpaid/partial",
                    ),
                  ),
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: Color(0xFFF1F5F9),
                  ),
                  SwitchListTile(
                    value: budgetAlerts,
                    onChanged: (v) {
                      setState(() => budgetAlerts = v);
                      _save(_kBudget, v);
                    },
                    title: const Text(
                      "Budget alerts",
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                    subtitle: const Text("Alert when spending hits limits"),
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
