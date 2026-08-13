import 'package:flutter/material.dart';
import 'package:pos_bill/core/design_tokens/app_colors.dart';
import 'package:pos_bill/core/design_tokens/spacing.dart';
import 'package:pos_bill/core/design_tokens/shadows.dart';
import 'package:pos_bill/core/design_tokens/typography.dart';

class AppSnackBar {
  static void show(
    BuildContext context, {
    required String message,
    String? title,
    IconData? icon,
    Color? backgroundColor,
    Color textColor = Colors.white,
    Duration duration = const Duration(seconds: 4),
  }) {
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    scaffoldMessenger.hideCurrentSnackBar();
    scaffoldMessenger.showSnackBar(
      SnackBar(
        backgroundColor: backgroundColor ?? AppColors.bgDarkNavy,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        margin: const EdgeInsets.all(AppSpacing.lg),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppShadows.borderRadiusMD),
          side: BorderSide(
            color: (backgroundColor ?? AppColors.bgDarkNavy).withOpacity(0.2),
            width: 1,
          ),
        ),
        duration: duration,
        content: Row(
          children: [
            if (icon != null) ...[
              Container(
                padding: const EdgeInsets.all(AppSpacing.xs),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: textColor, size: 20),
              ),
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null)
                    Text(
                      title,
                      style: AppTypography.titleSM.copyWith(
                        color: textColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  Text(
                    message,
                    style: AppTypography.bodySM.copyWith(
                      color: textColor.withOpacity(0.9),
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

  static void success(BuildContext context, String message, {String? title}) {
    show(
      context,
      message: message,
      title: title ?? 'Success',
      icon: Icons.check_circle_outline_rounded,
      backgroundColor: AppColors.success,
    );
  }

  static void error(BuildContext context, String message, {String? title}) {
    show(
      context,
      message: message,
      title: title ?? 'Error',
      icon: Icons.error_outline_rounded,
      backgroundColor: AppColors.error,
    );
  }

  static void warning(BuildContext context, String message, {String? title}) {
    show(
      context,
      message: message,
      title: title ?? 'Warning',
      icon: Icons.warning_amber_rounded,
      backgroundColor: AppColors.warning,
    );
  }

  static void info(BuildContext context, String message, {String? title}) {
    show(
      context,
      message: message,
      title: title ?? 'Info',
      icon: Icons.info_outline_rounded,
      backgroundColor: AppColors.info,
    );
  }
}
