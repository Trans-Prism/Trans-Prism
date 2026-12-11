import 'package:flutter/material.dart';

import '../../models/gender_identity.dart';
import '../../services/theme_service.dart';
import '../../theme/glass_theme.dart';
import '../../utils/currency.dart';
import '../../widgets/glass_sheet.dart';
import '../../widgets/glass_surface.dart';

const Map<String, String> profilePrefixOptions = {
  '': '不显示',
  'Mr': 'Mr.',
  'Ms': 'Ms.',
  'Mrs': 'Mrs.',
  'Miss': 'Miss.',
  'Mx': 'Mx.',
  'Dr': 'Dr.',
  '__custom__': '自定义...',
};

void showGreetingBottomSheet({
  required BuildContext context,
  required ThemeService themeService,
  required String namePrefix,
  required TextEditingController greetingController,
  required TextEditingController customPrefixController,
  required bool initialCustomPrefix,
  required ValueChanged<bool> onCustomPrefixChanged,
  required ValueChanged<String> onGreetingNameChanged,
  required ValueChanged<String> onNamePrefixChanged,
}) {
  var customPrefix = initialCustomPrefix;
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
      var currentPrefix = namePrefix;
      return GlassSheet(
        showGrabHandle: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(ctx).bottom,
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: StatefulBuilder(
                builder: (BuildContext context, StateSetter setModalState) {
                  final selectedKey =
                      profilePrefixOptions.containsKey(currentPrefix)
                          ? currentPrefix
                          : '__custom__';
                  final pillBg = isDark
                      ? const Color(0xFF24242C)
                      : Colors.grey.shade50;

                  return Column(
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
                        '设置个人称呼',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? const Color(0xFFEDEDF0)
                              : const Color(0xFF333333),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '设置首页问候语中显示的称呼和名字前缀',
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark
                              ? const Color(0xFF98989E)
                              : const Color(0xFF8A8A86),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          '前缀',
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark
                                ? const Color(0xFF98989E)
                                : const Color(0xFF8A8A86),
                          ),
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: profilePrefixOptions.entries.map((e) {
                          final isSelected = e.key == selectedKey &&
                              (!customPrefix || e.key == '__custom__');
                          return GlassSurface(
                            onTap: () {
                              if (e.key == '__custom__') {
                                setModalState(() => customPrefix = true);
                                onCustomPrefixChanged(true);
                              } else {
                                setModalState(() {
                                  customPrefix = false;
                                  currentPrefix = e.key;
                                });
                                onCustomPrefixChanged(false);
                                onNamePrefixChanged(e.key);
                              }
                            },
                            solidColor: isSelected
                                ? themeService.themeColor
                                    .withValues(alpha: 0.12)
                                : pillBg,
                            borderColor:
                                isSelected ? themeService.themeColor : null,
                            borderRadius: 12,
                            shadow: false,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 10),
                            child: Text(
                              e.value,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: isSelected
                                    ? themeService.themeColor
                                    : (isDark
                                        ? const Color(0xFFEDEDF0)
                                        : const Color(0xFF333333)),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      if (customPrefix) ...[
                        const SizedBox(height: 12),
                        TextField(
                          controller: customPrefixController,
                          decoration: InputDecoration(
                            labelText: '自定义前缀',
                            filled: true,
                            fillColor: isDark
                                ? const Color(0xFF24242C)
                                : Colors.grey.shade50,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          onChanged: (v) {
                            if (v.isNotEmpty) {
                              currentPrefix = v;
                              onNamePrefixChanged(v);
                            }
                          },
                        ),
                      ],
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          '称呼',
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark
                                ? const Color(0xFF98989E)
                                : const Color(0xFF8A8A86),
                          ),
                        ),
                      ),
                      TextField(
                        controller: greetingController,
                        decoration: InputDecoration(
                          hintText: '默认：伙伴',
                          hintStyle: TextStyle(
                            fontSize: 14,
                            color: isDark
                                ? const Color(0xFF6B6B76)
                                : const Color(0xFFB0B0B8),
                          ),
                          filled: true,
                          fillColor: isDark
                              ? const Color(0xFF24242C)
                              : Colors.grey.shade50,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onChanged: (v) {
                          onGreetingNameChanged(v.isEmpty ? '伙伴' : v);
                        },
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton(
                          onPressed: () => Navigator.pop(ctx),
                          style: FilledButton.styleFrom(
                            backgroundColor: themeService.themeColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            '完成',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      );
    },
  );
}

void showGenderBottomSheet({
  required BuildContext context,
  required String currentIdentity,
  required Color themeColor,
  required ValueChanged<String> onIdentityChanged,
}) {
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
                  '选择性别认同',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? const Color(0xFFEDEDF0)
                        : const Color(0xFF333333),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '修改后将立即更新首页推荐内容',
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark
                        ? const Color(0xFF98989E)
                        : const Color(0xFF8A8A86),
                  ),
                ),
                const SizedBox(height: 20),
                ...GenderIdentity.values.map((id) {
                  final selected = id == currentIdentity;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: selected
                            ? BorderSide(color: themeColor, width: 1.5)
                            : BorderSide.none,
                      ),
                      tileColor: selected
                          ? themeColor.withValues(alpha: 0.06)
                          : (isDark
                              ? const Color(0xFF24242C)
                              : Colors.grey.shade50),
                      leading: Icon(
                        id == GenderIdentity.mtf
                            ? Icons.female
                            : id == GenderIdentity.ftm
                                ? Icons.male
                                : Icons.transgender,
                        color: selected
                            ? themeColor
                            : (isDark
                                ? Colors.grey.shade400
                                : Colors.grey.shade500),
                      ),
                      title: Text(
                        GenderIdentity.label(id),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected
                              ? themeColor
                              : (isDark
                                  ? const Color(0xFFEDEDF0)
                                  : const Color(0xFF333333)),
                        ),
                      ),
                      trailing: selected
                          ? Icon(Icons.check_circle,
                              color: themeColor, size: 22)
                          : null,
                      onTap: () {
                        onIdentityChanged(id);
                        Navigator.pop(ctx);
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      );
    },
  );
}

void showStyleSelectionSheet(
    BuildContext context, bool isDark, ThemeService themeService) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: GlassTheme.modalBarrierColor(context),
    isScrollControlled: true,
    builder: (context) {
      return GlassSheet(
        showGrabHandle: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 12, bottom: 20),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF38383A)
                    : const Color(0xFFE5E5EA),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Text(
                    '选择主题风格',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ListenableBuilder(
              listenable: themeService,
              builder: (context, _) {
                return Column(
                  children: [
                    _buildStyleOption(
                      context,
                      title: '简约风',
                      subtitle: '类 Claude、喜茶的小清新柔和圆角卡片',
                      value: 'minimal',
                      currentValue: themeService.themeStyle,
                      onChanged: (val) {
                        themeService.setThemeStyle(val);
                        Navigator.pop(context);
                      },
                      isDark: isDark,
                    ),
                    _buildStyleOption(
                      context,
                      title: '毛玻璃',
                      subtitle: 'Windows7 · 半透明模糊材质',
                      value: 'liquid',
                      currentValue: themeService.themeStyle,
                      onChanged: (val) {
                        themeService.setThemeStyle(val);
                        Navigator.pop(context);
                      },
                      isDark: isDark,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 32),
          ],
        ),
      );
    },
  );
}

Widget _buildStyleOption(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String value,
  required String currentValue,
  required Function(String) onChanged,
  required bool isDark,
}) {
  final isSelected = value == currentValue;
  return InkWell(
    onTap: () => onChanged(value),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight:
                        isSelected ? FontWeight.w600 : FontWeight.normal,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark
                        ? Colors.grey.shade400
                        : Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
          if (isSelected)
            Icon(
              Icons.check_circle,
              color: Theme.of(context).primaryColor,
            )
          else
            Icon(
              Icons.circle_outlined,
              color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
            ),
        ],
      ),
    ),
  );
}

void showThemeBottomSheet(BuildContext context, ThemeService themeService) {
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
                  '选择主题模式',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? const Color(0xFFEDEDF0)
                        : const Color(0xFF333333),
                  ),
                ),
                const SizedBox(height: 16),
                _buildThemeOption(
                  ctx: ctx,
                  themeService: themeService,
                  mode: ThemeMode.light,
                  icon: Icons.light_mode,
                  iconColor: Colors.amber.shade600,
                  label: '浅色模式',
                  desc: '始终使用浅色外观',
                  selected: themeService.themeMode == ThemeMode.light,
                ),
                const SizedBox(height: 8),
                _buildThemeOption(
                  ctx: ctx,
                  themeService: themeService,
                  mode: ThemeMode.dark,
                  icon: Icons.dark_mode,
                  iconColor: themeService.themeColor,
                  label: '深色模式',
                  desc: '始终使用深色外观',
                  selected: themeService.themeMode == ThemeMode.dark,
                ),
                const SizedBox(height: 8),
                _buildThemeOption(
                  ctx: ctx,
                  themeService: themeService,
                  mode: ThemeMode.system,
                  icon: Icons.settings_brightness,
                  iconColor: const Color(0xFF8E8E93),
                  label: '跟随系统',
                  desc: isDark ? '当前跟随系统 → 深色' : '当前跟随系统 → 浅色',
                  selected: themeService.themeMode == ThemeMode.system,
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

Widget _buildThemeOption({
  required BuildContext ctx,
  required ThemeService themeService,
  required ThemeMode mode,
  required IconData icon,
  required Color iconColor,
  required String label,
  required String desc,
  required bool selected,
}) {
  return ListTile(
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: selected
          ? BorderSide(color: themeService.themeColor, width: 1.5)
          : BorderSide.none,
    ),
    tileColor:
        selected ? themeService.themeColor.withValues(alpha: 0.06) : null,
    leading: Icon(icon, color: iconColor, size: 24),
    title: Text(
      label,
      style: TextStyle(
        fontSize: 15,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
    ),
    subtitle: Text(
      desc,
      style: const TextStyle(fontSize: 12, color: Colors.grey),
    ),
    trailing: selected
        ? Icon(Icons.check_circle, color: themeService.themeColor, size: 22)
        : null,
    onTap: () {
      themeService.setThemeMode(mode);
      Navigator.pop(ctx);
    },
  );
}

Future<Currency?> showCurrencySelectionSheet(
  BuildContext context,
  Currency currentCurrency,
) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final secondaryColor = isDark ? Colors.white70 : const Color(0xFF8A8A86);

  return showModalBottomSheet<Currency>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) {
      return Container(
        decoration: BoxDecoration(
          color: Theme.of(ctx).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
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
            const SizedBox(height: 16),
            const Text(
              '用药成本 · 币种',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              '仅更换显示符号，不做汇率换算。',
              style: TextStyle(fontSize: 12, color: secondaryColor),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (final c in CurrencyFormat.presets)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${c.symbol}  ${c.label}',
                          style: const TextStyle(fontSize: 14),
                        ),
                        subtitle: Text(
                          c.code,
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: c.code == currentCurrency.code
                            ? Icon(
                                Icons.check_rounded,
                                color: Theme.of(ctx).colorScheme.primary,
                              )
                            : null,
                        onTap: () => Navigator.pop(ctx, c),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
