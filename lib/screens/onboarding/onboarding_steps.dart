part of 'onboarding_wizard.dart';

extension _OnboardingStepsExt on _OnboardingWizardState {
  Widget _buildPermissionStep(bool isDark) {
    final titleColor = isDark ? Colors.white : const Color(0xFF1C1C1E);
    final bodyColor = isDark ? Colors.white70 : const Color(0xFF6A6A66);
    return ListView(
      children: [
        _buildStepHeader(
          isDark,
          Icons.shield_rounded,
          '隐私与权限',
          '在授权前，请了解我们的承诺。',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: GlassCard(
            borderRadius: 16,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TransPrism 是一个公益的、无广告的离线优先项目。',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: titleColor,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '我们绝不会发送任何广告内容，也不会调取您手机的任何内容，更不会上传您的数据。所有数据仅保存在您的设备本地。',
                  style: TextStyle(fontSize: 14, height: 1.6, color: bodyColor),
                ),
                const SizedBox(height: 14),
                Divider(
                  height: 1,
                  color: isDark ? Colors.white12 : Colors.black12,
                ),
                const SizedBox(height: 14),
                Text(
                  '接下来申请的系统权限仅用于「用药提醒」功能：',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: titleColor,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '• 通知权限：在用药时间准时提醒你\n'
                  '• 精确闹钟：确保提醒准时触发\n'
                  '• 忽略电池优化：防止系统杀后台导致漏提醒',
                  style: TextStyle(fontSize: 13, height: 1.7, color: bodyColor),
                ),
                const SizedBox(height: 10),
                Text(
                  '你可以随时在系统设置中撤销这些权限。',
                  style: TextStyle(fontSize: 12, height: 1.5, color: bodyColor),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        // 授权按钮（状态化）：点击触发系统权限申请，样式随授权结果变化
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SizedBox(
            width: double.infinity,
            child: _buildPermissionButton(),
          ),
        ),
      ],
    );
  }

  /// 权限授权按钮：根据 _permissionGranted 状态显示不同样式。
  Widget _buildPermissionButton() {
    if (_permissionGranted == true) {
      // 已授权：莫兰迪鼠尾草绿成功指示器（静态，不可重复点击）
      return Container(
        width: double.infinity,
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0xFF7FA67D),
          borderRadius: BorderRadius.circular(14),
        ),
        alignment: Alignment.center,
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
            SizedBox(width: 8),
            Text('已开启提醒权限',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      );
    }
    // 未授权或未请求：可点击触发系统权限申请（品牌粉，与全站主题色一致）
    return FilledButton.icon(
      onPressed: _isCommitting ? null : _requestPermissions,
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFFF5A9B8),
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(48),
        elevation: 3,
        shadowColor: const Color(0xFFF5A9B8).withValues(alpha: 0.30),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      icon: const Icon(Icons.notifications_active_rounded, size: 20),
      label: Text(
        _permissionGranted == false ? '重新授予提醒权限' : '授予提醒权限',
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    );
  }

  // ════════════════════════════════════════════════════════════
  //  步骤 2：性别认同
  // ════════════════════════════════════════════════════════════
  Widget _buildIdentityStep(bool isDark) {
    return ListView(
      children: [
        _buildStepHeader(
          isDark,
          Icons.transgender,
          '你的认同方向',
          '我们会据此定制主页展示的内容。仅保存在本地。',
        ),
        _buildOptionTile(
          isDark: isDark,
          title: 'MtF (跨性别女性)',
          subtitle: '展现女性特质 / 获取 MtF 实用指南',
          icon: Icons.female,
          selected: _genderIdentity == GenderIdentity.mtf,
          onTap: () => _updateState(() => _genderIdentity = GenderIdentity.mtf),
        ),
        _buildOptionTile(
          isDark: isDark,
          title: 'FtM (跨性别男性)',
          subtitle: '展现男性特质 / 获取 FtM 实用指南',
          icon: Icons.male,
          selected: _genderIdentity == GenderIdentity.ftm,
          onTap: () => _updateState(() => _genderIdentity = GenderIdentity.ftm),
        ),
        _buildOptionTile(
          isDark: isDark,
          title: 'Non-Binary (非二元性别)',
          subtitle: '探索多元自我 / 获取通用支持',
          icon: Icons.transgender,
          accent: Colors.purple,
          selected: _genderIdentity == GenderIdentity.nb,
          onTap: () => _updateState(() => _genderIdentity = GenderIdentity.nb),
        ),
      ],
    );
  }

  // ════════════════════════════════════════════════════════════
  //  步骤 2：明暗配色（棱镜梗）
  // ════════════════════════════════════════════════════════════
  Widget _buildThemeModeStep(bool isDark) {
    return ListView(
      children: [
        _buildStepHeader(
          isDark,
          Icons.settings_brightness,
          '明暗配色',
          '选择光盒的光影状态。选择即实时预览。',
        ),
        _buildOptionTile(
          isDark: isDark,
          title: '☀️ 白天模式：折射白昼',
          subtitle: '“把阳光散成七彩，全亮呈现。”',
          icon: Icons.light_mode_rounded,
          selected: _themeMode == ThemeMode.light,
          onTap: () => _selectThemeMode(ThemeMode.light),
        ),
        _buildOptionTile(
          isDark: isDark,
          title: '🌙 黑暗模式：吸收余光',
          subtitle: '“光线在此弯折，开启深夜护眼模式。”',
          icon: Icons.dark_mode_rounded,
          selected: _themeMode == ThemeMode.dark,
          onTap: () => _selectThemeMode(ThemeMode.dark),
        ),
        _buildOptionTile(
          isDark: isDark,
          title: '🌓 跟随系统：随光流转',
          subtitle: '“棱镜自适应：随系统的光影呼吸而变。”',
          icon: Icons.settings_brightness_rounded,
          selected: _themeMode == ThemeMode.system,
          onTap: () => _selectThemeMode(ThemeMode.system),
        ),
      ],
    );
  }

  // ════════════════════════════════════════════════════════════
  //  步骤 3：配色风格
  // ════════════════════════════════════════════════════════════
  Widget _buildStyleStep(bool isDark) {
    return ListView(
      children: [
        _buildStepHeader(
          isDark,
          Icons.palette_rounded,
          '配色风格',
          '选择光盒的材质质感。选择即实时预览。',
        ),
        _buildOptionTile(
          isDark: isDark,
          title: '简约风',
          subtitle: '类 Claude、喜茶的小清新柔和圆角卡片',
          icon: Icons.circle_rounded,
          selected: _themeStyle == 'minimal',
          onTap: () => _selectThemeStyle('minimal'),
        ),
        _buildOptionTile(
          isDark: isDark,
          title: '毛玻璃',
          subtitle: 'Windows7 · 半透明模糊材质',
          icon: Icons.blur_on_rounded,
          selected: _themeStyle == 'liquid',
          onTap: () => _selectThemeStyle('liquid'),
        ),
      ],
    );
  }

  // ════════════════════════════════════════════════════════════
  //  步骤 4：称呼前缀 + 称呼
  // ════════════════════════════════════════════════════════════
  Widget _buildGreetingStep(bool isDark) {
    final titleColor = isDark ? Colors.white : const Color(0xFF2A2A28);
    final subColor = isDark ? Colors.white70 : Colors.black54;
    return ListView(
      children: [
        _buildStepHeader(
          isDark,
          Icons.waving_hand_rounded,
          '怎么称呼你',
          '用于首页问候语。留空即默认「伙伴」。',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '前缀',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: subColor,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _OnboardingWizardState._prefixOptions.entries.map((e) {
              final selected = _namePrefix == e.key;
              return ChoiceChip(
                label: Text(e.value),
                selected: selected,
                selectedColor: const Color(0xFFF5A9B8).withValues(alpha: 0.35),
                onSelected: (_) => _updateState(() => _namePrefix = e.key),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '称呼',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: subColor,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: GlassCard(
            borderRadius: 14,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: TextField(
              controller: _greetingController,
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: '默认：伙伴',
                hintStyle: TextStyle(color: subColor),
              ),
              style: TextStyle(color: titleColor, fontSize: 16),
              onChanged: (v) => _greetingName = v.trim(),
            ),
          ),
        ),
      ],
    );
  }

  // ════════════════════════════════════════════════════════════
  //  步骤 5：免责声明（去冰冷化）
  // ════════════════════════════════════════════════════════════
  Widget _buildDisclaimerStep(bool isDark) {
    final titleColor = isDark ? Colors.white : const Color(0xFF2A2A28);
    final bodyColor = isDark ? Colors.white70 : Colors.black87;
    return ListView(
      children: [
        _buildStepHeader(
          isDark,
          Icons.favorite_rounded,
          '使用须知',
          '在开始前，请花一点时间了解这两件小事。',
        ),
        _buildDisclaimerCard(
          isDark: isDark,
          icon: Icons.wifi_tethering_rounded,
          title: '关于网络',
          body: '稳态光盒本质上是一个本地阅读器与离线工具箱。它不会、也不能提供任何'
              'VPN、翻墙或代理功能——所有网络请求仅用于获取开源文本资料。\n\n'
              '你可以随时在系统设置里撤销它的网络权限，这不会影响本地数据。',
          accent: const Color(0xFF7C9EFF),
        ),
        const SizedBox(height: 14),
        _buildDisclaimerCard(
          isDark: isDark,
          icon: Icons.healing_rounded,
          title: '关于血药浓度模拟',
          body: '内置的血药浓度模拟基于公开数学模型估算，仅供医师参考，不构成任何'
              '医疗建议。\n\n'
              '请在医师指导下进行 HRT，切勿仅凭模拟结果自行用药或调整剂量。'
              '请以实际血液检测结果为准；如有不适请立即就医。18 岁以下请在'
              '监护人及医生指导下使用。',
          accent: const Color(0xFFF5A9B8),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: GlassCard(
            borderRadius: 14,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: CheckboxListTile(
              value: _disclaimerAgreed,
              onChanged: (v) => _updateState(() => _disclaimerAgreed = v ?? false),
              activeColor: const Color(0xFFF5A9B8),
              title: Text(
                '我已阅读并同意以上说明',
                style: TextStyle(fontSize: 15, color: titleColor),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            '开发者不对因使用本应用而导致的任何直接或间接后果承担法律责任。',
            style: TextStyle(fontSize: 12, height: 1.5, color: bodyColor),
          ),
        ),
      ],
    );
  }

  Widget _buildDisclaimerCard({
    required bool isDark,
    required IconData icon,
    required String title,
    required String body,
    required Color accent,
  }) {
    final titleColor = isDark ? Colors.white : const Color(0xFF2A2A28);
    final bodyColor = isDark ? Colors.white70 : Colors.black87;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GlassCard(
        borderRadius: 16,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: accent, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: titleColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              body,
              style: TextStyle(fontSize: 14, height: 1.6, color: bodyColor),
            ),
          ],
        ),
      ),
    );
  }

  // ════════════════════════════════════════════════════════════
  //  步骤 6：少女祈祷中（过渡动画页，后台无实际操作）
  // ════════════════════════════════════════════════════════════
  Widget _buildPrayingStep(bool isDark) {
    final titleColor = isDark ? Colors.white : const Color(0xFF1C1C1E);
    final subColor = isDark ? Colors.white70 : const Color(0xFF8E8E93);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // 加载动画：品牌粉旋转指示器（仅展示，不做任何后台工作）
          const SizedBox(
            width: 46,
            height: 46,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFF5A9B8)),
            ),
          ),
          const SizedBox(height: 28),
          Text(
            '少女祈祷中...',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: titleColor,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '稳态光盒正在为您专属定制...',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, height: 1.5, color: subColor),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════════
  //  步骤 7：完成
  // ════════════════════════════════════════════════════════════
  Widget _buildCompleteStep(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.auto_awesome_rounded,
              size: 72, color: isDark ? Colors.white : const Color(0xFF1C1C1E)),
          const SizedBox(height: 20),
          Text(
            '一切就绪 ✨',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : const Color(0xFF1C1C1E),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '光盒已为你调好。随时可在「我的」里重新调整任何设置。',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.6,
              color: isDark ? Colors.white70 : Colors.black54,
            ),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════════
  //  底部操作栏
  // ════════════════════════════════════════════════════════════
  Widget _buildBottomBar(bool isDark) {
    // 欢迎页：CTA 与跳过已内嵌进中央卡片，底部栏留空。
    if (_currentStep == _OnboardingWizardState._stepWelcome) {
      return const SizedBox.shrink();
    }

    // 祈祷过渡页：自动推进，无操作按钮，底部栏留空。
    if (_currentStep == _OnboardingWizardState._stepPraying) {
      return const SizedBox.shrink();
    }

    // 完成页：进入
    if (_currentStep == _OnboardingWizardState._stepComplete) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        child: FilledButton(
          onPressed: _isCommitting ? null : _commit,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFF5A9B8),
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
          ),
          child: _isCommitting
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('进入稳态光盒', style: TextStyle(fontSize: 16)),
        ),
      );
    }

    // 中间步骤：上一步 / 下一步（免责未勾选则禁用）
    final nextLabel = _currentStep == _OnboardingWizardState._stepDisclaimer
        ? '同意并继续'
        : (_currentStep == _OnboardingWizardState._stepPermission
            ? (_permissionGranted == true ? '继续' : '暂不授权，继续')
            : '下一步');
    final canNext = _canAdvanceFromDisclaimer;
    // 「继续 / 下一步」统一使用品牌粉，与全站主题色一致。
    const nextBg = Color(0xFFF5A9B8);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Row(
        children: [
          if (_currentStep > _OnboardingWizardState._stepWelcome)
            TextButton(
              onPressed: _isCommitting ? null : _back,
              child: Text(
                '上一步',
                style: TextStyle(
                  color: isDark ? Colors.white70 : Colors.black54,
                ),
              ),
            ),
          const Spacer(),
          FilledButton(
            onPressed: (_isCommitting || !canNext) ? null : _next,
            style: FilledButton.styleFrom(
              backgroundColor: nextBg,
              foregroundColor: Colors.white,
              disabledBackgroundColor: nextBg.withValues(alpha: 0.4),
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
            ),
            child: _isCommitting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(nextLabel, style: const TextStyle(fontSize: 16)),
          ),
        ],
      ),
    );
  }
}
