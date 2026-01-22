import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

enum HeaderLeading { menu, back, none }

class GradientHeader extends StatelessWidget {
  final String title;
  final HeaderLeading leading;
  final VoidCallback? onLeading; // menu or back callback
  final VoidCallback? onProfile;
  final Widget? child;

  const GradientHeader({
    super.key,
    required this.title,
    this.leading = HeaderLeading.menu,
    this.onLeading,
    this.onProfile,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    final leadingWidget = switch (leading) {
      HeaderLeading.menu => IconButton(
        onPressed: onLeading,
        icon: const Icon(Icons.menu_rounded, color: Colors.white),
      ),
      HeaderLeading.back => IconButton(
        onPressed: onLeading ?? () => Navigator.pop(context),
        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
      ),
      HeaderLeading.none => const SizedBox(width: 48),
    };

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
      decoration: BoxDecoration(
        gradient: AppColors.gradient,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(26),
          bottomRight: Radius.circular(26),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Row(
              children: [
                leadingWidget,
                Expanded(
                  child: Center(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                // InkWell(
                //   onTap: onProfile,
                //   child: Container(
                //     width: 36,
                //     height: 36,
                //     decoration: BoxDecoration(
                //       color: Colors.white.withOpacity(0.25),
                //       shape: BoxShape.circle,
                //     ),
                //     child: const Icon(
                //       Icons.person_rounded,
                //       color: Colors.white,
                //     ),
                //   ),
                // ),
              ],
            ),
            if (child != null) ...[const SizedBox(height: 14), child!],
          ],
        ),
      ),
    );
  }
}
