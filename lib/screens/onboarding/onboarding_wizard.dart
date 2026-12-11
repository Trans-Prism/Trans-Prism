import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/gender_identity.dart';
import '../../services/notification_service.dart';
import '../../services/permission_manager.dart';
import '../../services/theme_service.dart';
import '../../storage/disclaimer_repository.dart';
import '../../storage/gender_identity_repository.dart';
import '../../widgets/glass_card.dart';

part 'onboarding_steps.dart';

/// 首次启动 Onboarding 向导
///
/// 一次性引导新用户完成：性别认同 → 明暗配色 → 配色风格 → 称呼前缀/称呼 →
/// 免责同意，最后落盘并标记 `onboarding_completed`，后续不再弹出。
///
/// 任意步骤均可「跳过」——跳过即接受全部默认值（MtF + 跟随系统 + 简约风 +
/// 无前缀 + 伙伴）并**跳转到「使用须知（免责声明）」步骤**；用户必须勾选同意
/// 免责后才能完成进入主界面，不允许直接跳过同意环节。
///
/// 严守 ADR-001（仅 SharedPreferences）/ ADR-002（纯 StatefulWidget + setState）/
/// ADR-010（双风格 GlassCard 自适应）。所有设置项复用既有 SP 键，不另起一套。
class OnboardingWizard extends StatefulWidget {
  final ThemeService themeService;

  /// 向导完成（含跳过）后回调，由 [AppRootController] 重新加载状态并重建。
  final Future<void> Function() onCompleted;

  const OnboardingWizard({
    super.key,
    required this.themeService,
    required this.onCompleted,
  });

  @override
  State<OnboardingWizard> createState() => _OnboardingWizardState();
}

class _OnboardingWizardState extends State<OnboardingWizard> {
  late final PageController _pageController;
  int _currentStep = 0;

  // ── 选择状态（默认值 = Skip 默认值，单一来源） ──
  String _genderIdentity = GenderIdentity.mtf;
  ThemeMode _themeMode = ThemeMode.system;
  String _themeStyle = 'minimal'; // 'minimal' | 'liquid'
  String _namePrefix = ''; // '' = 不显示
  String _greetingName = ''; // 空 → 落盘时写 '伙伴'
  bool _disclaimerAgreed = false;

  // 称呼前缀选项（与 ProfileTab._prefixOptions 保持一致，避免双源漂移）
  static const Map<String, String> _prefixOptions = {
    '': '不显示',
    'Mr': 'Mr.',
    'Ms': 'Ms.',
    'Mrs': 'Mrs.',
    'Miss': 'Miss.',
    'Mx': 'Mx.',
    'Dr': 'Dr.',
  };

  bool _isCommitting = false;

  /// 权限授权状态：null=未请求，true=已授权，false=已拒绝。
  bool? _permissionGranted;

  /// 「少女祈祷中」过渡页的自动推进定时器（仅展示动画，后台无实际操作）。
  Timer? _prayingTimer;

  late final TextEditingController _greetingController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _greetingController = TextEditingController(text: _greetingName);
  }

  @override
  void dispose() {
    _prayingTimer?.cancel();
    _pageController.dispose();
    _greetingController.dispose();
    super.dispose();
  }

  void _updateState(VoidCallback fn) => setState(fn);

  // ── 步骤定义 ──
  static const int _stepWelcome = 0;
  static const int _stepPermission = 1; // 隐私与权限说明 + 系统权限申请
  static const int _stepDisclaimer = 6;
  static const int _stepPraying = 7; // 「少女祈祷中」过渡页（免责后、完成前）
  static const int _stepComplete = 8;
  static const int _totalSteps = 9;

  bool get _isLastStep => _currentStep == _stepComplete;

  /// 免责步骤的「下一步」需先勾选同意。
  bool get _canAdvanceFromDisclaimer =>
      _currentStep != _stepDisclaimer || _disclaimerAgreed;

  void _goToStep(int step) {
    if (step < 0 || step >= _totalSteps) return;
    _pageController.animateToPage(
      step,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  /// 进入「少女祈祷中」过渡页后，延时自动推进到完成页（纯展示动画，无后台操作）。
  void _startPrayingTimer() {
    _prayingTimer?.cancel();
    _prayingTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted && _currentStep == _stepPraying) {
        _goToStep(_stepComplete);
      }
    });
  }

  void _next() {
    if (_isLastStep) {
      _commit();
      return;
    }
    if (!_canAdvanceFromDisclaimer) return;
    _goToStep(_currentStep + 1);
  }

  /// 触发系统级权限申请（通知 / 精确闹钟 / 忽略电池优化），并更新授权状态。
  /// 不推进步骤——推进由底部「继续」按钮负责，授权与否均可继续。
  Future<void> _requestPermissions() async {
    if (_isCommitting) return;
    bool granted = false;
    try {
      await NotificationService().requestPermission();
      await PermissionManager().requestAllCriticalPermissions();
      granted = await NotificationService().hasPermission();
    } catch (_) {
      granted = false;
    }
    if (!mounted) return;
    setState(() => _permissionGranted = granted);
  }

  void _back() {
    if (_currentStep > 0) _goToStep(_currentStep - 1);
  }

  /// 跳过：接受默认选择并跳转到「使用须知（免责声明）」步骤。
  /// 不自动同意免责、不直接完成——必须由用户在免责页勾选同意后才能继续并完成。
  void _skip() {
    if (_isCommitting) return;
    setState(() {
      _genderIdentity = GenderIdentity.mtf;
      _themeMode = ThemeMode.system;
      _themeStyle = 'minimal';
      _namePrefix = '';
      _greetingName = '';
      _disclaimerAgreed = false; // 强制用户在免责页手动勾选
    });
    _goToStep(_stepDisclaimer);
  }

  /// 落盘全部选择 + 标记完成，然后通知 AppRootController 重建。
  Future<void> _commit() async {
    if (_isCommitting) return;
    setState(() => _isCommitting = true);

    try {
      final prefs = await SharedPreferences.getInstance();

      // 1. 性别认同
      await GenderIdentityRepository().saveIdentity(_genderIdentity);

      // 2. 主题模式 / 风格（走 ThemeService setter，触发 MaterialApp 重建）
      await widget.themeService.setThemeMode(_themeMode);
      await widget.themeService.setThemeStyle(_themeStyle);

      // 3. 称呼前缀 / 称呼（空称呼回退默认「伙伴」）
      await prefs.setString('user_name_prefix', _namePrefix);
      await prefs.setString(
        'user_greeting_name',
        _greetingName.isEmpty ? '伙伴' : _greetingName,
      );

      // 4. 免责同意
      await DisclaimerRepository().setAccepted();

      // 5. 完成标志（后续不再弹出向导）
      await prefs.setBool('onboarding_completed', true);

      if (!mounted) return;
      await widget.onCompleted();
    } catch (e) {
      if (mounted) {
        setState(() => _isCommitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('初始化失败：$e')),
        );
      }
    }
  }

  // ════════════════════════════════════════════════════════════
  //  主题模式 / 风格：选择即实时预览（调用 setter 即时生效）
  // ════════════════════════════════════════════════════════════
  Future<void> _selectThemeMode(ThemeMode mode) async {
    setState(() => _themeMode = mode);
    await widget.themeService.setThemeMode(mode);
  }

  Future<void> _selectThemeStyle(String style) async {
    setState(() => _themeStyle = style);
    await widget.themeService.setThemeStyle(style);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: Container(
        decoration: _buildBackground(context),
        child: SafeArea(
          child: Column(
            children: [
              // 顶部进度槽：固定高度。欢迎/完成页留空占位，但保持高度恒定，
              // 避免翻页时 PageView 视口高度突变导致 animateToPage 卡顿/回弹。
              SizedBox(
                height: 64,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: (_currentStep != _stepWelcome &&
                          _currentStep != _stepPraying &&
                          _currentStep != _stepComplete)
                      ? _buildProgressHeader(isDark)
                      : const SizedBox.shrink(),
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _pageController,
                  physics: const NeverScrollableScrollPhysics(),
                  onPageChanged: (i) {
                    setState(() => _currentStep = i);
                    if (i == _stepPraying) {
                      _startPrayingTimer();
                    } else {
                      _prayingTimer?.cancel();
                    }
                  },
                  children: [
                    _buildWelcomeStep(isDark),
                    _buildPermissionStep(isDark),
                    _buildIdentityStep(isDark),
                    _buildThemeModeStep(isDark),
                    _buildStyleStep(isDark),
                    _buildGreetingStep(isDark),
                    _buildDisclaimerStep(isDark),
                    _buildPrayingStep(isDark),
                    _buildCompleteStep(isDark),
                  ],
                ),
              ),
              // 底部操作槽：固定高度，内容底对齐。欢迎页 CTA 已在卡片内，此处留空占位。
              SizedBox(
                height: 80,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: _buildBottomBar(isDark),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── 背景：与主页统一，使用当前主题的 scaffoldBackgroundColor ──
  // 取消全屏高饱和渐变，改为主页同款极浅暖灰底（亮色 #F9F8F6 / 暗色随主题），
  // 让向导与全站视觉一致；品牌色仅作点缀（Logo / 主按钮 / 高亮文本）。
  BoxDecoration _buildBackground(BuildContext context) {
    return BoxDecoration(color: Theme.of(context).scaffoldBackgroundColor);
  }

  // ════════════════════════════════════════════════════════════
  //  顶部进度
  // ════════════════════════════════════════════════════════════
  Widget _buildProgressHeader(bool isDark) {
    final active = _currentStep; // 1..5 为可跳过步骤
    const totalSkippable = 6;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Row(
        children: [
          if (_currentStep > _stepWelcome)
            IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: _back,
              tooltip: '上一步',
            ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(totalSkippable, (i) {
                final stepIndex = i + 1; // 1..5
                final filled = stepIndex <= active;
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: filled ? 22 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: filled
                        ? const Color(0xFFF5A9B8)
                        : (isDark ? Colors.white24 : Colors.black12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                );
              }),
            ),
          ),
          // 右上角跳过（与右下角跳过同义，提供双入口）
          TextButton(
            onPressed: _isCommitting ? null : _skip,
            child: Text(
              '跳过',
              style: TextStyle(
                color: isDark ? Colors.white70 : Colors.black54,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════════
  //  步骤 0：欢迎
  // ════════════════════════════════════════════════════════════
  Widget _buildWelcomeStep(bool isDark) {
    // 与主页统一的设计 Token：深灰标题 / 中灰正文 / 品牌粉点缀。
    final titleColor = isDark ? Colors.white : const Color(0xFF1C1C1E);
    final bodyColor = isDark ? Colors.white70 : const Color(0xFF8E8E93);
    final skipColor = isDark ? Colors.white70 : const Color(0xFF8E8E93);
    const subtitleColor = Color(0xFFC49EA8); // 低饱和灰粉（副标隐退，不抢主标题）
    const ctaColor = Color(0xFFF5A9B8); // 品牌粉（与全站主题色一致）
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          const Spacer(flex: 1),
          // 主页同款白卡：简约风=纯白圆角+柔弥散阴影，液态风=毛玻璃。
          // CTA 与跳过均内嵌卡片底部，整卡垂直居中。
          GlassCard(
            borderRadius: 28,
            padding: const EdgeInsets.fromLTRB(24, 36, 24, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Top：六边形框 TP Logo + TRANS PRISM 字标
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset('assets/logo_in.png', height: 40),
                    const SizedBox(width: 10),
                    Text(
                      'TRANS PRISM',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                        color: titleColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                // Title
                Text(
                  '欢迎来到稳态光盒',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: titleColor,
                  ),
                ),
                const SizedBox(height: 8),
                // Subtitle
                const Text(
                  '—— 初始化向导 ——',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: subtitleColor,
                    letterSpacing: 4,
                  ),
                ),
                const SizedBox(height: 14),
                // Body
                Text(
                  '让我们用几步，把光盒调到最贴合你的样子。\n所有选择仅保存在本机，随时可在「我的」里修改。',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: bodyColor,
                  ),
                ),
                const SizedBox(height: 28),
                // 主按钮：进入向导（满宽圆角，品牌粉底白字 + 微弱粉阴影）
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _isCommitting ? null : _next,
                    style: FilledButton.styleFrom(
                      backgroundColor: ctaColor,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(52),
                      elevation: 4,
                      shadowColor:
                          const Color(0xFFF5A9B8).withValues(alpha: 0.25),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      '进入向导',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                // 次按钮：跳过（极简文字，加大点击域）
                TextButton(
                  onPressed: _isCommitting ? null : _skip,
                  style: TextButton.styleFrom(
                    foregroundColor: skipColor,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text('跳过',
                      style: TextStyle(fontSize: 14, color: skipColor)),
                ),
              ],
            ),
          ),
          const Spacer(flex: 1),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════════
  //  通用：步骤标题
  // ════════════════════════════════════════════════════════════
  Widget _buildStepHeader(
    bool isDark,
    IconData icon,
    String title,
    String subtitle,
  ) {
    final titleColor = isDark ? Colors.white : const Color(0xFF2A2A28);
    final subColor = isDark ? Colors.white70 : Colors.black54;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 30, color: const Color(0xFFF5A9B8)),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: titleColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(fontSize: 14, height: 1.5, color: subColor),
          ),
        ],
      ),
    );
  }

  // ── 通用选择卡 ──
  Widget _buildOptionTile({
    required bool isDark,
    required String title,
    required String subtitle,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
    Color? accent,
  }) {
    final brand = accent ?? const Color(0xFFF5A9B8);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: GlassCard(
        onTap: onTap,
        borderRadius: 16,
        padding: const EdgeInsets.all(14),
        surfaceColor:
            selected ? brand.withValues(alpha: isDark ? 0.22 : 0.16) : null,
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: brand.withValues(alpha: selected ? 0.30 : 0.14),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: brand, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : const Color(0xFF2A2A28),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: isDark ? Colors.white60 : Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(Icons.check_circle_rounded, color: brand, size: 24),
          ],
        ),
      ),
    );
  }

  // ════════════════════════════════════════════════════════════
  //  步骤 1：隐私与权限
  // ════════════════════════════════════════════════════════════
}
