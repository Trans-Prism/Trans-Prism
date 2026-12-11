import 'package:flutter/material.dart';

import '../../services/meds_widget_service.dart';
import '../../services/theme_service.dart';
import '../../services/tracker_port_config.dart';
import '../../theme/glass_theme.dart';
import '../../utils/data_migration_service.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/battery_optimization_guide_card.dart';
import '../../widgets/glass_sheet.dart';
import '../tracker_screen.dart';

Future<void> showTrackerPortSheet(
  BuildContext context,
  ThemeService themeService,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final barrierColor = GlassTheme.modalBarrierColor(context);

  final initialMode = await TrackerPortConfig.readMode();
  final initialCustom = await TrackerPortConfig.readCustomPort();
  if (!context.mounted) return;

  var newMode = initialMode;
  var newCustomPort = initialCustom;
  final portController = TextEditingController(text: '$initialCustom');
  String? portError;

  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: barrierColor,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      final sheetIsDark = Theme.of(ctx).brightness == Brightness.dark;
      return StatefulBuilder(
        builder: (context, setSheetState) {
          final textColor =
              sheetIsDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333);
          final secondaryTextColor =
              sheetIsDark ? const Color(0xFF8E8E96) : const Color(0xFF8A8A86);

          void validatePort() {
            final v = int.tryParse(portController.text.trim());
            if (v == null || !TrackerPortConfig.isValidCustomPort(v)) {
              portError =
                  '请输入 ${TrackerPortConfig.minPort} ~ ${TrackerPortConfig.maxPort} 之间的端口号';
            } else {
              portError = null;
              newCustomPort = v;
            }
            setSheetState(() {});
          }

          return GlassSheet(
            showGrabHandle: false,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      '血药浓度模拟端口',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '修改端口会影响已录入的血药浓度模拟数据的可见性',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: secondaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 20),
                    _buildPortModeOption(
                      isDark: sheetIsDark,
                      themeColor: themeService.themeColor,
                      selected: newMode == TrackerPortConfig.modeSmart,
                      icon: Icons.auto_fix_high_rounded,
                      title: '智能（推荐）',
                      desc: '默认 53140，被占用自动顺延；端口不变时数据持续可见',
                      onTap: () {
                        newMode = TrackerPortConfig.modeSmart;
                        setSheetState(() {});
                      },
                    ),
                    const SizedBox(height: 8),
                    _buildPortModeOption(
                      isDark: sheetIsDark,
                      themeColor: themeService.themeColor,
                      selected: newMode == TrackerPortConfig.modeCustom,
                      icon: Icons.tune_rounded,
                      title: '自定义',
                      desc: '手动指定端口；更换端口后旧数据将不可见',
                      onTap: () {
                        newMode = TrackerPortConfig.modeCustom;
                        setSheetState(() {});
                      },
                    ),
                    if (newMode == TrackerPortConfig.modeCustom) ...[
                      const SizedBox(height: 16),
                      TextField(
                        controller: portController,
                        keyboardType: TextInputType.number,
                        maxLength: 5,
                        decoration: InputDecoration(
                          labelText: '端口号',
                          hintText: '1024 ~ 65535',
                          errorText: portError,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onChanged: (_) => validatePort(),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text(
                      '提示：血药浓度模拟数据保存在页面内置存储中，且按端口隔离。'
                      '修改端口后，此前录入的数据在新端口下将不可见（数据仍在设备上、'
                      '未删除；切回原端口可恢复）。如需保留，请先在血药浓度模拟页面'
                      '使用其内置导出功能完成备份——本页面无法代为导出。',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.6,
                        color: secondaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        onPressed: () async {
                          if (newMode == TrackerPortConfig.modeCustom) {
                            validatePort();
                            if (portError != null) return;
                          }
                          final changed = newMode != initialMode ||
                              (newMode == TrackerPortConfig.modeCustom &&
                                  newCustomPort != initialCustom);
                          if (!changed) {
                            if (ctx.mounted) Navigator.pop(ctx);
                            return;
                          }
                          final confirmed = await _confirmPortChange(context);
                          if (confirmed != true) return;
                          await TrackerPortConfig.save(
                            mode: newMode,
                            customPort: newCustomPort,
                          );
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text('端口设置已保存，重启应用后生效'),
                            ),
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        child: const Text('保存'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

Future<bool?> _confirmPortChange(BuildContext context) {
  return AppDialog.show<bool>(
    context,
    icon: Icons.warning_amber_rounded,
    iconColor: const Color(0xFFFFB74D),
    title: '确认修改端口？',
    message: '修改端口后，此前在该端口下录入的血药浓度模拟数据将不可见'
        '（数据仍在设备上、未删除；切回原端口可恢复）。\n\n'
        '如需保留数据，请先在血药浓度模拟页面使用其内置导出功能完成备份'
        '——本页面无法代为导出。',
    actions: const [
      AppDialogAction<bool>(label: '确认修改', value: true),
      AppDialogAction<bool>(label: '取消', value: false, isPrimary: true),
    ],
  );
}

Widget _buildPortModeOption({
  required bool isDark,
  required Color themeColor,
  required bool selected,
  required IconData icon,
  required String title,
  required String desc,
  required VoidCallback onTap,
}) {
  return ListTile(
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: selected
          ? BorderSide(color: themeColor, width: 1.5)
          : BorderSide.none,
    ),
    tileColor: selected ? themeColor.withValues(alpha: 0.06) : null,
    leading: Icon(
      icon,
      color: selected
          ? themeColor
          : (isDark ? Colors.grey.shade400 : Colors.grey.shade500),
    ),
    title: Text(
      title,
      style: TextStyle(
        fontSize: 15,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333),
      ),
    ),
    subtitle: Text(
      desc,
      style: TextStyle(
        fontSize: 12,
        color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
      ),
    ),
    trailing: selected
        ? Icon(Icons.check_circle, color: themeColor, size: 22)
        : null,
    onTap: onTap,
  );
}

Future<void> showAddToHomeSheet(
  BuildContext context,
  Color themeColor,
) async {
  final canPin = await MedsWidgetService.canPin();
  if (!context.mounted) return;

  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: GlassTheme.modalBarrierColor(context),
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final titleColor =
          isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333);
      return GlassSheet(
        showGrabHandle: false,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  '用药小组件',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: titleColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  canPin
                      ? '选一个尺寸，系统会弹出「添加到主屏幕」确认框'
                      : '当前设备不支持一键添加，可按下面方式手动添加',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 16),
                if (canPin) ...[
                  _buildWidgetSizeOption(
                    hostContext: context,
                    sheetContext: ctx,
                    themeColor: themeColor,
                    size: MedsWidgetService.sizeMedium,
                    icon: Icons.calendar_view_day_rounded,
                    title: '3×4 一览',
                    desc: '今日用药清单 · 近 7 天打卡 · 点行即记',
                  ),
                  const SizedBox(height: 8),
                  _buildWidgetSizeOption(
                    hostContext: context,
                    sheetContext: ctx,
                    themeColor: themeColor,
                    size: MedsWidgetService.sizeSmall,
                    icon: Icons.donut_large_rounded,
                    title: '2×2 下一剂',
                    desc: '只显示下一剂 · 环形倒计时 · 一键打卡',
                  ),
                ] else
                  _buildWidgetManualHint(titleColor, themeColor),
              ],
            ),
          ),
        ),
      );
    },
  );
}

Widget _buildWidgetSizeOption({
  required BuildContext hostContext,
  required BuildContext sheetContext,
  required Color themeColor,
  required String size,
  required IconData icon,
  required String title,
  required String desc,
}) {
  return ListTile(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    leading: Icon(icon, color: themeColor, size: 24),
    title: Text(
      title,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    ),
    subtitle: Text(
      desc,
      style: const TextStyle(fontSize: 12, color: Colors.grey),
    ),
    trailing: const Icon(Icons.add_circle_outline, size: 22),
    onTap: () async {
      Navigator.pop(sheetContext);
      final ok = await MedsWidgetService.pin(size: size);
      if (!hostContext.mounted) return;
      ScaffoldMessenger.of(hostContext).showSnackBar(
        SnackBar(
          content: Text(ok ? '已请求添加到主屏幕' : '添加失败，请长按桌面手动添加'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    },
  );
}

Widget _buildWidgetManualHint(Color titleColor, Color themeColor) {
  return Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: themeColor.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '手动添加方式',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: titleColor,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          '1. 长按桌面空白处\n'
          '2. 选择「小组件」\n'
          '3. 找到 Trans Prism，选「今日用药」或「待服用」',
          style: TextStyle(fontSize: 13, height: 1.7),
        ),
      ],
    ),
  );
}

void showBatteryOptimizationDialog(BuildContext context) {
  AppDialog.custom<void>(
    context,
    padding: EdgeInsets.zero,
    builder: (_) => ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 600),
      child: const SingleChildScrollView(
        child: BatteryOptimizationGuideCard(),
      ),
    ),
  );
}

void showDataManagementBottomSheet(
  BuildContext context,
  bool isDark,
  ThemeService themeService,
) {
  showModalBottomSheet(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                '数据管理',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: isDark
                      ? const Color(0xFFEDEDF0)
                      : const Color(0xFF333333),
                ),
              ),
              const SizedBox(height: 20),
              ListTile(
                leading:
                    Icon(Icons.backup_rounded, color: themeService.themeColor),
                title: const Text('导出数据（迁移专用）',
                    style: TextStyle(fontWeight: FontWeight.w500)),
                subtitle: const Text('导出所有本地数据为 JSON 备份文件'),
                onTap: () {
                  Navigator.pop(ctx);
                  _handleExportData(context);
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.unarchive_rounded,
                    color: themeService.themeColor),
                title: const Text('导入数据',
                    style: TextStyle(fontWeight: FontWeight.w500)),
                subtitle: const Text('从备份 JSON 文件恢复数据到本机'),
                onTap: () {
                  Navigator.pop(ctx);
                  _handleImportData(context);
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> _handleExportData(BuildContext context) async {
  final acknowledged = await AppDialog.confirm(
    context,
    icon: Icons.info_outline,
    iconColor: const Color(0xFFE57373),
    title: '备份提示',
    message:
        'PK 血药浓度模拟数据请在血药浓度板块内的设置进行单独导出，当前备份操作不包含血药浓度模拟数据。',
    cancelText: '取消',
    confirmText: '我已知晓',
    barrierDismissible: false,
  );
  if (acknowledged != true) return;
  if (!context.mounted) return;

  if (!DataMigrationService.hasOyamaController) {
    await TrackerScreen.ensureBackgroundInitialized();
  }
  final success = await DataMigrationService.exportData();
  if (!context.mounted) return;
  if (success) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('✅ 数据已成功导出，请妥善保管备份文件'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  } else {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('导出已取消或未找到可导出数据'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

Future<void> _handleImportData(BuildContext context) async {
  if (!DataMigrationService.hasOyamaController) {
    await TrackerScreen.ensureBackgroundInitialized();
  }
  final success = await DataMigrationService.importData();
  if (!context.mounted) return;
  if (success) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('✅ 数据已成功导入，建议重启 App 以完全生效'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 4),
      ),
    );
  } else {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('导入已取消或文件格式不正确'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
