import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

class AppScaffold extends StatelessWidget {
  final Widget body;

  final int currentIndex;
  final ValueChanged<int> onIndexChanged;
  final List<BottomNavigationBarItem> items;

  const AppScaffold({
    super.key,
    required this.body,
    required this.currentIndex,
    required this.onIndexChanged,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: body,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: currentIndex,
        onTap: onIndexChanged,
        items: items,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: AppColors.purple,
        unselectedItemColor: AppColors.textMuted,
        showUnselectedLabels: true,
      ),
    );
  }
}
