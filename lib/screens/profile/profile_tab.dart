import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../models/gender_identity.dart';
import '../../services/theme_service.dart';
import '../../services/update_service.dart';
import '../../utils/currency.dart';
import '../../widgets/glass_surface.dart';
import '../../widgets/update_dialog.dart';
import '../about_screen.dart';
import '../links_screen.dart';
import '../medication_cost_screen.dart';
import '../onboarding/onboarding_wizard.dart';
import 'profile_advanced_sheets.dart';
import 'profile_appearance_sheets.dart';

class ProfileTab extends StatefulWidget {
  final String genderIdentity;
  final ValueChanged<String> onIdentityChanged;
  final String greetingName;
  final String namePrefix;
  final ValueChanged<String> onGreetingNameChanged;
  final ValueChanged<String> onNamePrefixChanged;
  final ThemeService themeService;

  const ProfileTab({
    super.key,
    required this.genderIdentity,
    required this.onIdentityChanged,
    required this.greetingName,
    required this.namePrefix,
    required this.onGreetingNameChanged,
    required this.onNamePrefixChanged,
    required this.themeService,
  });

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  late TextEditingController _greetingController;
  bool _customPrefix = false;
  late TextEditingController _customPrefixController;
  Currency _currency = CurrencyFormat.cny;

  @override
  void initState() {
    super.initState();
    _loadCurrency();
    _greetingController = TextEditingController(
      text: (widget.greetingName.isEmpty || widget.greetingName == '伙伴')
          ? ''
          : widget.greetingName,
    );
    _customPrefix = !profilePrefixOptions.containsKey(widget.namePrefix) &&
        widget.namePrefix.isNotEmpty;
    _customPrefixController = TextEditingController(
      text: _customPrefix ? widget.namePrefix : '',
    );
  }

  @override
  void didUpdateWidget(ProfileTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.greetingName != oldWidget.greetingName) {
      _greetingController.text =
          (widget.greetingName.isEmpty || widget.greetingName == '伙伴')
              ? ''
              : widget.greetingName;
    }
  }

  @override
  void dispose() {
    _greetingController.dispose();
    _customPrefixController.dispose();
    super.dispose();
  }

  Future<void> _loadCurrency() async {
    final c = await CurrencyFormat.current();
    if (!mounted) return;
    setState(() => _currency = c);
  }

  Future<void> _handleCheckUpdate(BuildContext context) async {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('正在检查更新...'),
        duration: Duration(seconds: 1),
        behavior: SnackBarBehavior.floating,
      ),
    );

    final result = await UpdateService().checkForUpdate();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    if (result.hasUpdate &&
        result.latestVersion != null &&
        result.downloadUrl != null) {
      UpdateDialog.show(
        context,
        version: result.latestVersion!,
        releaseNotes: result.releaseNotes,
        downloadUrl: result.downloadUrl!,
      );
    } else if (result.networkError) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('网络连接失败，请检查网络后重试'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Color(0xFFE57373),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('已是最新版本 🎉'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _pickCurrency(BuildContext context) async {
    final selected = await showCurrencySelectionSheet(context, _currency);
    if (selected == null) return;
    await CurrencyFormat.set(selected);
    if (!mounted) return;
    setState(() => _currency = selected);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('币种已切换为 ${selected.symbol} ${selected.label}（仅显示符号）'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final themeService = widget.themeService;
    final secondaryTextColor =
        isDark ? Colors.white70 : const Color(0xFF8A8A86);

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      children: [
        _buildSectionHeader('身份与资料', isDark: isDark),
        _buildSettingsTile(
          isDark: isDark,
          leadingIcon: Icons.transgender,
          title: '性别认同',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                GenderIdentity.label(widget.genderIdentity),
                style: TextStyle(fontSize: 13, color: secondaryTextColor),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right,
                size: 18,
                color: isDark ? Colors.grey.shade600 : Colors.grey.shade400,
              ),
            ],
          ),
          onTap: () => showGenderBottomSheet(
            context: context,
            currentIdentity: widget.genderIdentity,
            themeColor: themeService.themeColor,
            onIdentityChanged: widget.onIdentityChanged,
          ),
        ),
        _buildSettingsTile(
          isDark: isDark,
          leadingIcon: Icons.badge_outlined,
          title: '个人称呼',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${widget.namePrefix.isNotEmpty ? '${widget.namePrefix} ' : ''}${widget.greetingName.isNotEmpty ? widget.greetingName : '伙伴'}',
                style: TextStyle(fontSize: 13, color: secondaryTextColor),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right,
                size: 18,
                color: isDark ? Colors.grey.shade600 : Colors.grey.shade400,
              ),
            ],
          ),
          onTap: () => showGreetingBottomSheet(
            context: context,
            themeService: themeService,
            namePrefix: widget.namePrefix,
            greetingController: _greetingController,
            customPrefixController: _customPrefixController,
            initialCustomPrefix: _customPrefix,
            onCustomPrefixChanged: (v) => _customPrefix = v,
            onGreetingNameChanged: widget.onGreetingNameChanged,
            onNamePrefixChanged: widget.onNamePrefixChanged,
          ),
        ),
        const SizedBox(height: 12),
        _buildSectionHeader('外观与显示', isDark: isDark),
        _buildSettingsTile(
          isDark: isDark,
          leadingIcon: _themeModeIcon(widget.themeService.themeMode),
          title: '主题模式',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _themeModeName(widget.themeService.themeMode),
                style: TextStyle(fontSize: 13, color: secondaryTextColor),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right,
                size: 18,
                color: isDark ? Colors.grey.shade600 : Colors.grey.shade400,
              ),
            ],
          ),
          onTap: () => showThemeBottomSheet(context, themeService),
        ),
        ListenableBuilder(
          listenable: themeService,
          builder: (context, _) {
            return _buildSettingsTile(
              isDark: isDark,
              leadingIcon: Icons.interests_outlined,
              title: '主题风格',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    themeService.themeStyle == 'minimal' ? '简约风' : '毛玻璃',
                    style: TextStyle(fontSize: 13, color: secondaryTextColor),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right,
                      size: 16, color: secondaryTextColor),
                ],
              ),
              onTap: () =>
                  showStyleSelectionSheet(context, isDark, themeService),
            );
          },
        ),
        ListenableBuilder(
          listenable: themeService,
          builder: (context, _) {
            return _buildSettingsTile(
              isDark: isDark,
              leadingIcon: Icons.palette_outlined,
              title: '主题色',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildMiniColorDot(
                    color: const Color(0xFFF5A9B8),
                    isSelected: themeService.themeColor.toARGB32() ==
                        const Color(0xFFF5A9B8).toARGB32(),
                    onTap: () =>
                        themeService.setThemeColor(const Color(0xFFF5A9B8)),
                    isDark: isDark,
                  ),
                  const SizedBox(width: 8),
                  _buildMiniColorDot(
                    color: const Color(0xFF5BCEFA),
                    isSelected: themeService.themeColor.toARGB32() ==
                        const Color(0xFF5BCEFA).toARGB32(),
                    onTap: () =>
                        themeService.setThemeColor(const Color(0xFF5BCEFA)),
                    isDark: isDark,
                  ),
                  const SizedBox(width: 8),
                  _buildMiniColorDot(
                    color: const Color(0xFFD97757),
                    isSelected: themeService.themeColor.toARGB32() ==
                        const Color(0xFFD97757).toARGB32(),
                    onTap: () =>
                        themeService.setThemeColor(const Color(0xFFD97757)),
                    isDark: isDark,
                  ),
                ],
              ),
              onTap: () {},
            );
          },
        ),
        const SizedBox(height: 12),
        _buildSettingsTile(
          isDark: isDark,
          leadingIcon: Icons.add_to_home_screen_rounded,
          title: '添加到主屏幕',
          onTap: () => showAddToHomeSheet(context, themeService.themeColor),
        ),
        const SizedBox(height: 12),
        _buildSectionHeader('高级', isDark: isDark),
        _buildSettingsTile(
          isDark: isDark,
          leadingIcon: Icons.notifications_active_outlined,
          title: '通知权限与保活',
          onTap: () => showBatteryOptimizationDialog(context),
        ),
        _buildSettingsTile(
          isDark: isDark,
          leadingIcon: Icons.sd_storage_outlined,
          title: '数据导出与恢复',
          onTap: () =>
              showDataManagementBottomSheet(context, isDark, themeService),
        ),
        _buildSettingsTile(
          isDark: isDark,
          leadingIcon: Icons.settings_ethernet_rounded,
          title: '血药浓度模拟端口',
          onTap: () => showTrackerPortSheet(context, themeService),
        ),
        _buildSettingsTile(
          isDark: isDark,
          leadingIcon: Icons.receipt_long_outlined,
          title: '用药成本明细',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const MedicationCostScreen(),
              ),
            );
          },
        ),
        _buildSettingsTile(
          isDark: isDark,
          leadingIcon: Icons.payments_outlined,
          title: '成本币种',
          trailing: Text(
            '${_currency.symbol} ${_currency.label}',
            style: TextStyle(
              fontSize: 12,
              color: isDark ? Colors.white70 : const Color(0xFF8A8A86),
            ),
          ),
          onTap: () => _pickCurrency(context),
        ),
        _buildSectionHeader('系统', isDark: isDark),
        _buildSettingsTile(
          isDark: isDark,
          leadingIcon: Icons.info_outline,
          title: '关于与支持',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const AboutScreen()),
            );
          },
        ),
        _buildSettingsTile(
          isDark: isDark,
          leadingIcon: Icons.link_rounded,
          title: '相关链接',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const LinksScreen()),
            );
          },
        ),
        _buildSettingsTile(
          isDark: isDark,
          leadingIcon: Icons.system_update_rounded,
          title: '检查更新',
          onTap: () => _handleCheckUpdate(context),
        ),
        _buildSettingsTile(
          isDark: isDark,
          leadingIcon: Icons.restart_alt_rounded,
          title: '再次进入向导',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => OnboardingWizard(
                  themeService: themeService,
                  onCompleted: () async {
                    if (context.mounted) Navigator.pop(context);
                  },
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 24),
        _buildVersionFooter(isDark: isDark),
      ],
    );
  }

  Widget _buildSectionHeader(String title, {required bool isDark}) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: isDark ? const Color(0xFF6B6B76) : const Color(0xFF8E8E93),
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildSettingsTile({
    required bool isDark,
    required IconData leadingIcon,
    required String title,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    final secondaryColor = isDark ? Colors.white70 : const Color(0xFF8A8A86);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: GlassSurface(
        borderRadius: 16,
        solidColor: isDark ? const Color(0xFF24242C) : Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color:
                    isDark ? const Color(0xFF333338) : const Color(0xFFEFEFEF),
                shape: BoxShape.circle,
              ),
              child: Icon(leadingIcon, size: 20, color: secondaryColor),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                  color: isDark
                      ? const Color(0xFFEDEDF0)
                      : const Color(0xFF333333),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            trailing ??
                Icon(
                  Icons.chevron_right,
                  color: secondaryColor,
                  size: 16,
                ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniColorDot({
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: isSelected
                ? (isDark ? Colors.white : Colors.black)
                : Colors.transparent,
            width: 2,
          ),
          boxShadow: [
            if (isSelected)
              BoxShadow(
                color: color.withValues(alpha: 0.4),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
          ],
        ),
      ),
    );
  }

  IconData _themeModeIcon(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return Icons.light_mode;
      case ThemeMode.dark:
        return Icons.dark_mode;
      case ThemeMode.system:
        return Icons.settings_brightness;
    }
  }

  String _themeModeName(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return '浅色';
      case ThemeMode.dark:
        return '深色';
      case ThemeMode.system:
        return '跟随系统';
    }
  }

  Widget _buildVersionFooter({required bool isDark}) {
    return FutureBuilder<PackageInfo>(
      future: PackageInfo.fromPlatform(),
      builder: (context, snapshot) {
        final version = snapshot.data?.version ?? '?.?.?';
        return Column(
          children: [
            Text(
              '当前版本 v$version',
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.grey.shade600 : Colors.grey.shade400,
              ),
            ),
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }
}
