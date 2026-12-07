import 'package:flutter/material.dart';
import 'package:eventpass/core/theme.dart';

/// Clean elevated card with soft border and subtle shadow.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.highlighted = false,
    this.onTap,
    this.borderRadius = 20,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool highlighted;
  final VoidCallback? onTap;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(borderRadius);
    final decoration = BoxDecoration(
      borderRadius: radius,
      gradient: highlighted && isDark
          ? LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.primary.withValues(alpha: 0.22),
                AppColors.secondary.withValues(alpha: 0.12),
                AppColors.darkSurface,
              ],
            )
          : null,
      color: isDark
          ? (highlighted ? null : Colors.white.withValues(alpha: 0.06))
          : Colors.white.withValues(alpha: highlighted ? 0.98 : 0.92),
      border: Border.all(
        color: isDark
            ? (highlighted
                ? AppColors.primary.withValues(alpha: 0.45)
                : Colors.white.withValues(alpha: 0.12))
            : (highlighted
                ? AppColors.primary.withValues(alpha: 0.28)
                : AppColors.lightBorder),
        width: 1.1,
      ),
      boxShadow: isDark
          ? null
          : [
              BoxShadow(
                color: AppColors.slateInk.withValues(
                  alpha: highlighted ? 0.07 : 0.04,
                ),
                blurRadius: highlighted ? 20 : 12,
                offset: const Offset(0, 6),
              ),
            ],
    );

    final content = Padding(padding: padding, child: child);
    if (onTap == null) {
      return DecoratedBox(
        decoration: decoration,
        child: Material(
          type: MaterialType.transparency,
          borderRadius: radius,
          child: content,
        ),
      );
    }
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: decoration,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: content,
        ),
      ),
    );
  }
}
