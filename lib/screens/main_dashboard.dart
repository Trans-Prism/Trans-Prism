import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../app/app_root_controller.dart';
import '../services/home_module_visibility.dart';
import '../services/theme_service.dart';
import '../services/update_service.dart';
import '../theme/glass_theme.dart';
import '../widgets/glass_surface.dart';
import '../widgets/liquid_glass_nav.dart';
import '../widgets/update_dialog.dart';
import 'home_tab.dart';
import 'profile/profile_tab.dart';
import 'wiki_tab.dart';
import 'workspace_tab.dart';

class MainDashboard extends StatefulWidget {
  final String genderIdentity;
  final ValueChanged<String> onIdentityChanged;
  final String greetingDisplayName;
  final String greetingName;
  final String namePrefix;
  final ValueChanged<String> onGreetingNameChanged;
  final ValueChanged<String> onNamePrefixChanged;
  final ThemeService themeService;

  const MainDashboard({
    super.key,
    required this.genderIdentity,
    required this.onIdentityChanged,
    required this.greetingDisplayName,
    required this.greetingName,
    required this.namePrefix,
    required this.onGreetingNameChanged,
    required this.onNamePrefixChanged,
    required this.themeService,
  });

  @override
  State<MainDashboard> createState() => _MainDashboardState();
}

class _MainDashboardState extends State<MainDashboard> {
  int _currentIndex = 0;
  bool _updateChecked = false;
  Map<String, bool> _moduleVisibility = {};

  @override
  void initState() {
    super.initState();
    _loadModuleVisibility();
    widgetTabRequest.addListener(_onWidgetTabRequest);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkForUpdate());
  }

  @override
  void dispose() {
    widgetTabRequest.removeListener(_onWidgetTabRequest);
    super.dispose();
  }

  void _onWidgetTabRequest() {
    final target = widgetTabRequest.value;
    if (target == null || !mounted) return;
    widgetTabRequest.value = null;
    if (target != _currentIndex) {
      setState(() => _currentIndex = target);
    }
  }

  Future<void> _loadModuleVisibility() async {
    final visibility = await HomeModuleVisibility.loadAll();
    if (!mounted) return;
    setState(() => _moduleVisibility = visibility);
  }

  Future<void> _checkForUpdate() async {
    if (_updateChecked) return;
    _updateChecked = true;

    final result = await UpdateService().checkForUpdate();
    if (!mounted) return;

    if (result.hasUpdate &&
        result.latestVersion != null &&
        result.downloadUrl != null) {
      UpdateDialog.show(
        context,
        version: result.latestVersion!,
        releaseNotes: result.releaseNotes,
        downloadUrl: result.downloadUrl!,
      );
    }
  }

  Future<void> _showHomeModuleSettings() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333);
    final originalConfig = Map<String, bool>.from(_moduleVisibility);

    final saved = await showModalBottomSheet<bool>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 24),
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
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        '首页模块配置',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        '选择在首页显示哪些模块',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Flexible(
                      child: ListView(
                        padding: EdgeInsets.zero,
                        children: HomeModuleVisibility.allKeys.map((key) {
                          final label =
                              HomeModuleVisibility.moduleLabels[key] ?? key;
                          final icon =
                              HomeModuleVisibility.moduleIcons[key] ?? '';
                          return SwitchListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 2,
                            ),
                            title: Text(
                              '$icon  $label',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: textColor,
                              ),
                            ),
                            value: _moduleVisibility[key] ?? true,
                            activeThumbColor: widget.themeService.themeColor,
                            onChanged: (value) {
                              setState(() {
                                _moduleVisibility[key] = value;
                              });
                              setSheetState(() {});
                            },
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton(
                          onPressed: () async {
                            await HomeModuleVisibility.saveAll(
                              _moduleVisibility,
                            );
                            if (ctx.mounted) Navigator.pop(ctx, true);
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: widget.themeService.themeColor,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          child: const Text('保存配置'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (saved != true && mounted) {
      setState(() {
        _moduleVisibility = Map<String, bool>.from(originalConfig);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333);
    final unselectedColor =
        isDark ? const Color(0xFF6B6B76) : const Color(0xFF8A8A86);

    return Scaffold(
      appBar: _buildAppBar(textColor, isDark),
      extendBody: true,
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 88),
            child: IndexedStack(
              index: _currentIndex,
              children: [
                HomeTab(
                  genderIdentity: widget.genderIdentity,
                  greetingDisplayName: widget.greetingDisplayName,
                  moduleVisibility: _moduleVisibility,
                ),
                WikiTab(identity: widget.genderIdentity),
                WorkspaceTab(genderIdentity: widget.genderIdentity),
                ProfileTab(
                  genderIdentity: widget.genderIdentity,
                  onIdentityChanged: widget.onIdentityChanged,
                  greetingName: widget.greetingName,
                  namePrefix: widget.namePrefix,
                  onGreetingNameChanged: widget.onGreetingNameChanged,
                  onNamePrefixChanged: widget.onNamePrefixChanged,
                  themeService: widget.themeService,
                ),
              ],
            ),
          ),
          Positioned(
            bottom: MediaQuery.paddingOf(context).bottom + 8,
            left: 16,
            right: 16,
            child: _buildPillNav(isDark, textColor, unselectedColor),
          ),
        ],
      ),
    );
  }

  Widget _buildPillNav(bool isDark, Color textColor, Color unselectedColor) {
    final tokens = GlassTheme.of(context);
    final isLiquid = tokens.isEnabled;

    final bgColor = isLiquid
        ? tokens.surfaceColor
        : (isDark
            ? const Color(0xFF24242C).withValues(alpha: 0.92)
            : Colors.white.withValues(alpha: 0.88));
    final blurSigma = isLiquid ? tokens.blurSigma : 20.0;

    final destinations = [
      (icon: Icons.home_outlined, selectedIcon: Icons.home, label: '首页'),
      (
        icon: Icons.menu_book_outlined,
        selectedIcon: Icons.menu_book,
        label: '资料库'
      ),
      (
        icon: Icons.grid_view_outlined,
        selectedIcon: Icons.grid_view,
        label: '工作台'
      ),
      (icon: Icons.person_outline, selectedIcon: Icons.person, label: '我的'),
    ];

    if (isLiquid) {
      return LiquidGlassNav(
        currentIndex: _currentIndex,
        onChanged: (i) => setState(() => _currentIndex = i),
        destinations: destinations,
        tokens: tokens,
        themeColor: widget.themeService.themeColor,
        unselectedColor: unselectedColor,
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(32),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          height: 60,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(32),
            border: isDark
                ? Border.all(
                    color: Colors.white.withValues(alpha: 0.06), width: 0.5)
                : null,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: List.generate(destinations.length, (index) {
              final dest = destinations[index];
              final isSelected = _currentIndex == index;
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _currentIndex = index),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isSelected ? dest.selectedIcon : dest.icon,
                        size: 22,
                        color: isSelected
                            ? widget.themeService.themeColor
                            : unselectedColor,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        dest.label,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w400,
                          color: isSelected
                              ? widget.themeService.themeColor
                              : unselectedColor,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(Color textColor, bool isDark) {
    const tabTitles = ['TRANS PRISM', '资料库', '工作台', '我的'];
    final tokens = GlassTheme.of(context);

    return AppBar(
      flexibleSpace: tokens.isEnabled
          ? ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: tokens.blurSigma,
                  sigmaY: tokens.blurSigma,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: tokens.surfaceColor,
                    border: Border(
                      bottom: BorderSide(
                        width: 0.5,
                        color: Colors.white.withValues(
                          alpha: tokens.highlightEdgeAlpha * 0.6,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            )
          : null,
      title: _currentIndex == 0
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset('assets/logo_in.png', height: 28),
                const SizedBox(width: 8),
                Text(
                  tabTitles[_currentIndex],
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                    color: textColor,
                  ),
                ),
              ],
            )
          : Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                tabTitles[_currentIndex],
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
            ),
      actions: _currentIndex == 0
          ? [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: GlassSurface(
                  onTap: _showHomeModuleSettings,
                  solidColor: isDark
                      ? Colors.white.withValues(alpha: 0.1)
                      : widget.themeService.themeColor.withValues(alpha: 0.08),
                  borderRadius: 20,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shadow: false,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.dashboard_customize_rounded,
                        size: 16,
                        color:
                            isDark ? Colors.white70 : const Color(0xFF00A2DF),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '自定义',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color:
                              isDark ? Colors.white70 : const Color(0xFF00A2DF),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ]
          : null,
    );
  }
}
