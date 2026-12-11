import 'package:flutter/material.dart';

import '../theme/glass_theme.dart';
import 'glass_dialog.dart';

/// 自绘弹窗动作按钮描述。
class AppDialogAction<T> {
  final String label;
  final T? value;
  final VoidCallback? onPressed;
  final bool isPrimary;
  final bool isDestructive;

  const AppDialogAction({
    required this.label,
    this.value,
    this.onPressed,
    this.isPrimary = false,
    this.isDestructive = false,
  });
}

/// 统一自绘弹窗入口 —— 彻底替代原生 Material `AlertDialog`。
///
/// 特点：
/// - 使用 `showGeneralDialog` 实现平滑淡入 + 轻微缩放动画，不使用系统默认 Dialog 框
/// - 容器基于 [GlassDialog] 自适应亮/暗色与 Minimal / Liquid 主题
/// - 按钮为自绘胶囊/圆角控件，视觉风格与主界面统一
class AppDialog {
  AppDialog._();

  static Future<T?> show<T>(
    BuildContext context, {
    IconData? icon,
    Color? iconColor,
    required String title,
    String? message,
    Widget? content,
    required List<AppDialogAction<T>> actions,
    bool barrierDismissible = true,
  }) {
    return custom<T>(
      context,
      barrierDismissible: barrierDismissible,
      builder: (ctx) => _AppDialogContent<T>(
        icon: icon,
        iconColor: iconColor,
        title: title,
        message: message,
        content: content,
        actions: actions,
      ),
    );
  }

  static Future<bool?> confirm(
    BuildContext context, {
    IconData? icon,
    Color? iconColor,
    required String title,
    String? message,
    Widget? content,
    String cancelText = '取消',
    String confirmText = '确定',
    bool destructive = false,
    bool barrierDismissible = true,
  }) {
    return show<bool>(
      context,
      icon: icon,
      iconColor: iconColor ?? (destructive ? const Color(0xFFE57373) : null),
      title: title,
      message: message,
      content: content,
      barrierDismissible: barrierDismissible,
      actions: [
        AppDialogAction<bool>(
          label: cancelText,
          value: false,
        ),
        AppDialogAction<bool>(
          label: confirmText,
          value: true,
          isPrimary: !destructive,
          isDestructive: destructive,
        ),
      ],
    );
  }

  static Future<T?> custom<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool barrierDismissible = true,
    double radius = 20,
    EdgeInsetsGeometry padding = const EdgeInsets.all(24),
  }) {
    final barrier = GlassTheme.modalBarrierColor(context);
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierLabel:
          MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: barrier,
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (ctx, animation, secondaryAnimation) {
        return GlassDialog(
          radius: radius,
          padding: padding,
          child: builder(ctx),
        );
      },
      transitionBuilder: (ctx, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }
}

class _AppDialogContent<T> extends StatelessWidget {
  final IconData? icon;
  final Color? iconColor;
  final String title;
  final String? message;
  final Widget? content;
  final List<AppDialogAction<T>> actions;

  const _AppDialogContent({
    this.icon,
    this.iconColor,
    required this.title,
    this.message,
    this.content,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textColor =
        isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333);
    final secondaryColor =
        isDark ? const Color(0xFFA0A0AA) : const Color(0xFF666662);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: (iconColor ?? primary).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 19, color: iconColor ?? primary),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
        if (message != null && message!.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            message!,
            style: TextStyle(
              fontSize: 14,
              height: 1.6,
              color: secondaryColor,
            ),
          ),
        ],
        if (content != null) ...[
          const SizedBox(height: 12),
          Flexible(
            child: SingleChildScrollView(
              child: DefaultTextStyle.merge(
                style: TextStyle(
                  fontSize: 14,
                  height: 1.6,
                  color: secondaryColor,
                ),
                child: content!,
              ),
            ),
          ),
        ],
        if (actions.isNotEmpty) ...[
          const SizedBox(height: 20),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: actions
                .map((action) => _buildActionButton(context, action, isDark))
                .toList(),
          ),
        ],
      ],
    );
  }

  Widget _buildActionButton(
    BuildContext context,
    AppDialogAction<T> action,
    bool isDark,
  ) {
    final primary = Theme.of(context).colorScheme.primary;
    const destructiveColor = Color(0xFFE57373);
    final secondaryText =
        isDark ? const Color(0xFFB4B4BE) : const Color(0xFF6A6A66);

    if (action.isPrimary || action.isDestructive) {
      final bg = action.isDestructive ? destructiveColor : primary;
      final fg = action.isDestructive
          ? Colors.white
          : (primary.computeLuminance() > 0.55
              ? const Color(0xFF3A1A22)
              : Colors.white);
      return GestureDetector(
        onTap: () {
          action.onPressed?.call();
          Navigator.of(context).pop(action.value);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            action.label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: () {
        action.onPressed?.call();
        Navigator.of(context).pop(action.value);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.black.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          action.label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: secondaryText,
          ),
        ),
      ),
    );
  }
}
