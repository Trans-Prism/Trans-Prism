part of '../hormone_converter_screen.dart';

extension _HormoneConverterWidgetsExt on _HormoneConverterScreenState {
  Widget _buildUnitDropdown({
    required String currentUnit,
    required ValueChanged<String> onChanged,
  }) {
    return _isLiquid
        ? _buildUnitDropdownLiquid(
            currentUnit: currentUnit, onChanged: onChanged)
        : _buildUnitDropdownMinimal(
            currentUnit: currentUnit, onChanged: onChanged);
  }

  Widget _buildUnitDropdownMinimal({
    required String currentUnit,
    required ValueChanged<String> onChanged,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final units = _selectedHormone.units;
    // 简约风：实色 Container 触发器（无边框，对照工作台简约药丸）。
    return PopupMenuButton<String>(
      initialValue: units.any((u) => u.symbol == currentUnit)
          ? currentUnit
          : units.first.symbol,
      offset: const Offset(0, 44),
      color: isDark ? const Color(0xFF24242C) : const Color(0xFFEDEDF0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onSelected: onChanged,
      itemBuilder: (context) => units.map((u) {
        return PopupMenuItem<String>(
          value: u.symbol,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                u.symbol,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: isDark
                      ? const Color(0xFFEDEDF0)
                      : const Color(0xFF333333),
                ),
              ),
              if (u.isCommon) ...[
                const SizedBox(width: 6),
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF5A9B8),
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        );
      }).toList(),
      child: Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            // 配色对照工作台简约药丸：0xFFF0EFEC / 0xFF2A2A28。
            color: isDark ? const Color(0xFF2A2A28) : const Color(0xFFF0EFEC),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                currentUnit,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? const Color(0xFFC7C7CC)
                      : const Color(0xFF6B6B76),
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.keyboard_arrow_down_rounded,
                  size: 16,
                  color: isDark
                      ? const Color(0xFF8E8E96)
                      : const Color(0xFF8E8E93)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUnitDropdownLiquid({
    required String currentUnit,
    required ValueChanged<String> onChanged,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final units = _selectedHormone.units;
    // 毛玻璃：GlassSurface 药丸触发器 + 光学边框。
    return PopupMenuButton<String>(
      initialValue: units.any((u) => u.symbol == currentUnit)
          ? currentUnit
          : units.first.symbol,
      offset: const Offset(0, 44),
      color: isDark ? const Color(0xFF24242C) : const Color(0xFFEDEDF0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onSelected: onChanged,
      itemBuilder: (context) => units.map((u) {
        return PopupMenuItem<String>(
          value: u.symbol,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                u.symbol,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: isDark
                      ? const Color(0xFFEDEDF0)
                      : const Color(0xFF333333),
                ),
              ),
              if (u.isCommon) ...[
                const SizedBox(width: 6),
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF5A9B8),
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        );
      }).toList(),
      child: GlassSurface(
        solidColor: isDark ? const Color(0xFF2A2A28) : const Color(0xFFF0EFEC),
        borderRadius: 12,
        shadow: false,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              currentUnit,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color:
                    isDark ? const Color(0xFFC7C7CC) : const Color(0xFF6B6B76),
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.keyboard_arrow_down_rounded,
                size: 16,
                color:
                    isDark ? const Color(0xFF8E8E96) : const Color(0xFF8E8E93)),
          ],
        ),
      ),
    );
  }

  // =======================================================================
  // 参考范围卡片 — 全场焦点高亮方案 —— 分发
  // =======================================================================
  Widget _buildReferenceRanges() {
    final matchedRanges = _toResult?.ranges ?? [];
    final visibleRanges =
        _selectedHormone.ranges.where((r) => r.isVisible).toList();

    if (visibleRanges.isEmpty) return const SizedBox.shrink();

    final matchedLabels = matchedRanges.map((r) => r.label).toSet();
    final hasAnyMatch = matchedLabels.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 14),
          child: Text(
            '参考范围',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFFEDEDF0)
                  : const Color(0xFF333333),
            ),
          ),
        ),
        ...visibleRanges.map((range) {
          final isMatched = matchedLabels.contains(range.label);
          final convertedRange =
              convertRangeToUnit(range, _toUnit, _selectedHormone);
          return _buildRangeCard(
            range: range,
            isMatched: isMatched,
            hasAnyMatch: hasAnyMatch,
            convertedRange: convertedRange,
          );
        }),
      ],
    );
  }

  Widget _buildRangeCard({
    required HormoneRange range,
    required bool isMatched,
    required bool hasAnyMatch,
    required ({double min, double max})? convertedRange,
  }) {
    return _isLiquid
        ? _buildRangeCardLiquid(
            range: range,
            isMatched: isMatched,
            hasAnyMatch: hasAnyMatch,
            convertedRange: convertedRange,
          )
        : _buildRangeCardMinimal(
            range: range,
            isMatched: isMatched,
            hasAnyMatch: hasAnyMatch,
            convertedRange: convertedRange,
          );
  }

  Widget _buildRangeCardMinimal({
    required HormoneRange range,
    required bool isMatched,
    required bool hasAnyMatch,
    required ({double min, double max})? convertedRange,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = _resolveTransFlagPalette(range.iconType);

    final IconData icon;
    switch (range.iconType) {
      case 'male':
        icon = Icons.male_rounded;
        break;
      case 'female':
        icon = Icons.female_rounded;
        break;
      case 'target':
        icon = Icons.my_location_rounded;
        break;
      case 'warning':
        icon = Icons.warning_amber_rounded;
        break;
      default:
        icon = Icons.info_outline_rounded;
    }

    final rangeText = convertedRange != null
        ? formatRangeText(
            convertedRange.min,
            convertedRange.max,
            hideMax: range.hideMax,
          )
        : formatRangeText(range.min, range.max, hideMax: range.hideMax);

    final bool dimmed = !isMatched && hasAnyMatch;

    // 配色对照首页简约卡片：常态白底/0xFF24242C；dimmed 用工作台搜索底色；命中保留品牌色微着色。
    final Color cardBg = isMatched
        ? palette.tintBg
        : dimmed
            ? (isDark ? const Color(0xFF2A2A28) : const Color(0xFFF0EFEC))
            : (isDark ? const Color(0xFF24242C) : Colors.white);
    final Color contentColor = isMatched
        ? palette.accent
        : (isDark ? const Color(0xFF8E8E96) : const Color(0xFF8E8E93));
    final Color labelColor = isMatched
        ? palette.onAccent
        : dimmed
            ? (isDark ? const Color(0xFF6B6B76) : const Color(0xFF999999))
            : (isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333));
    final Color badgeBg = isMatched
        ? palette.accent.withValues(alpha: 0.12)
        : (isDark ? const Color(0xFF333338) : const Color(0xFFE5E5EA));
    final Color badgeTextColor = isMatched
        ? palette.accent
        : (isDark ? const Color(0xFF8E8E96) : const Color(0xFF999999));

    // 简约风：实色卡片（对照首页/工作台简约卡片：实色 + 圆角 + 柔弥散阴影，无边框）。
    // 命中态保留品牌色边框 + 深度阴影（焦点高亮）；未命中态无边框 + 极轻阴影。
    return AnimatedScale(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutBack,
      scale: isMatched ? 1.02 : 1.0,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
        margin: EdgeInsets.only(bottom: isMatched ? 14 : 10),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border:
              isMatched ? Border.all(color: palette.solidBg, width: 2.0) : null,
          boxShadow: isMatched
              ? [
                  BoxShadow(
                    color: palette.solidBg.withValues(alpha: 0.20),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ]
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        padding: const EdgeInsets.all(20),
        child: _buildRangeCardContent(
          icon: icon,
          isMatched: isMatched,
          isDark: isDark,
          palette: palette,
          range: range,
          contentColor: contentColor,
          labelColor: labelColor,
          badgeBg: badgeBg,
          badgeTextColor: badgeTextColor,
          rangeText: rangeText,
          convertedRange: convertedRange,
        ),
      ),
    );
  }

  Widget _buildRangeCardLiquid({
    required HormoneRange range,
    required bool isMatched,
    required bool hasAnyMatch,
    required ({double min, double max})? convertedRange,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = _resolveTransFlagPalette(range.iconType);

    final IconData icon;
    switch (range.iconType) {
      case 'male':
        icon = Icons.male_rounded;
        break;
      case 'female':
        icon = Icons.female_rounded;
        break;
      case 'target':
        icon = Icons.my_location_rounded;
        break;
      case 'warning':
        icon = Icons.warning_amber_rounded;
        break;
      default:
        icon = Icons.info_outline_rounded;
    }

    final rangeText = convertedRange != null
        ? formatRangeText(
            convertedRange.min,
            convertedRange.max,
            hideMax: range.hideMax,
          )
        : formatRangeText(range.min, range.max, hideMax: range.hideMax);

    final bool dimmed = !isMatched && hasAnyMatch;

    final Color cardBg = isMatched
        ? palette.tintBg
        : dimmed
            ? (isDark ? const Color(0xFF2A2A28) : const Color(0xFFF0EFEC))
            : (isDark ? const Color(0xFF24242C) : Colors.white);
    final Color contentColor = isMatched
        ? palette.accent
        : (isDark ? const Color(0xFF8E8E96) : const Color(0xFF8E8E93));
    final Color labelColor = isMatched
        ? palette.onAccent
        : dimmed
            ? (isDark ? const Color(0xFF6B6B76) : const Color(0xFF999999))
            : (isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333));
    final Color badgeBg = isMatched
        ? palette.accent.withValues(alpha: 0.12)
        : (isDark ? const Color(0xFF333338) : const Color(0xFFE5E5EA));
    final Color badgeTextColor = isMatched
        ? palette.accent
        : (isDark ? const Color(0xFF8E8E96) : const Color(0xFF999999));

    // 毛玻璃：GlassSurface 卡，命中态品牌色折射边 + 发光阴影。
    return AnimatedScale(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutBack,
      scale: isMatched ? 1.02 : 1.0,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
        margin: EdgeInsets.only(bottom: isMatched ? 14 : 10),
        child: GlassSurface(
          solidColor: cardBg,
          borderColor: isMatched ? palette.solidBg : null,
          borderRadius: 18,
          shadow: isMatched,
          padding: const EdgeInsets.all(20),
          child: _buildRangeCardContent(
            icon: icon,
            isMatched: isMatched,
            isDark: isDark,
            palette: palette,
            range: range,
            contentColor: contentColor,
            labelColor: labelColor,
            badgeBg: badgeBg,
            badgeTextColor: badgeTextColor,
            rangeText: rangeText,
            convertedRange: convertedRange,
          ),
        ),
      ),
    );
  }

  /// 参考范围卡片公共内容（两套风格共用）。
  Widget _buildRangeCardContent({
    required IconData icon,
    required bool isMatched,
    required bool isDark,
    required _TransFlagPalette palette,
    required HormoneRange range,
    required Color contentColor,
    required Color labelColor,
    required Color badgeBg,
    required Color badgeTextColor,
    required String rangeText,
    required ({double min, double max})? convertedRange,
  }) {
    return Row(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 350),
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: isMatched
                ? palette.accent.withValues(alpha: 0.18)
                : (isDark ? const Color(0xFF333338) : const Color(0xFFE5E5EA)),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(
            icon,
            size: 22,
            color: isMatched
                ? palette.accent
                : (isDark ? const Color(0xFF6B6B76) : const Color(0xFFB0B0B8)),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                range.label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: labelColor,
                ),
              ),
              if (range.description.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  range.description,
                  style: TextStyle(
                    fontSize: 12,
                    color: contentColor,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        AnimatedContainer(
          duration: const Duration(milliseconds: 350),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: badgeBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '$rangeText ${convertedRange != null ? _toUnit : range.unit}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: badgeTextColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }

  // =======================================================================
  // 开源致谢 —— 分发
  // =======================================================================
  Widget _buildAttribution() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_isLiquid) {
      // 毛玻璃：GlassSurface 轻材质药丸包裹。
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: GlassSurface(
          shadow: false,
          borderRadius: 12,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Text(
            '换算算法及参考范围数据衍生自 MtF.wiki (CC BY-SA 4.0) 及网络公开经验数据',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              color: isDark ? Colors.white38 : Colors.black38,
            ),
          ),
        ),
      );
    }
    // 简约风：纯文本，无容器。
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Text(
        '换算算法及参考范围数据衍生自 MtF.wiki (CC BY-SA 4.0) 及网络公开经验数据',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11,
          color: isDark ? Colors.white38 : Colors.black38,
        ),
      ),
    );
  }
}

// ===========================================================================
// 跨性别旗帜色彩符号系统
// ===========================================================================

/// 根据 iconType 解析对应的跨旗色彩对
_TransFlagPalette _resolveTransFlagPalette(String? iconType) {
  switch (iconType) {
    case 'female':
    case 'target':
      return _TransFlagPalette.mtf;
    case 'male':
      return _TransFlagPalette.ftm;
    default:
      return _TransFlagPalette.neutral;
  }
}

/// 跨性别旗帜色板
///
/// 三组色彩对，分别对应 MtF / FtM / NB 社群识别色。
/// 每组包含六种颜色：
///   solidBg   — 品牌色完全不透明（用于边框）
///   tintBg    — 品牌色 15% 透明度微着色（命中激活态背景）
///   bgNormal  — 常态微光背景
///   bgMatched — 保留兼容
///   accent    — 主色（图标/数值文字/装饰）
///   onAccent  — 深色（命中标签文字）

class _TransFlagPalette {
  final Color solidBg;
  final Color tintBg;
  final Color bgNormal;
  final Color bgMatched;
  final Color accent;
  final Color onAccent;

  const _TransFlagPalette({
    required this.solidBg,
    required this.tintBg,
    required this.bgNormal,
    required this.bgMatched,
    required this.accent,
    required this.onAccent,
  });

  /// MtF — Pastel Pink (#F5A9B8) 跨性别旗帜粉色
  static const mtf = _TransFlagPalette(
    solidBg: Color(0xFFF5A9B8),
    tintBg: Color(0x26F5A9B8),
    bgNormal: Color(0x14F5A9B8),
    bgMatched: Color(0x29F5A9B8),
    accent: Color(0xFFB86B79),
    onAccent: Color(0xFF9B5A68),
  );

  /// FtM — Pastel Blue (#5BCEFA) 跨性别旗帜蓝色
  static const ftm = _TransFlagPalette(
    solidBg: Color(0xFFF5A9B8),
    tintBg: Color(0x265BCEFA),
    bgNormal: Color(0x145BCEFA),
    bgMatched: Color(0x295BCEFA),
    accent: Color(0xFF3884A0),
    onAccent: Color(0xFF2B6B82),
  );

  /// NB / 过渡 — Off-white 中性色
  static const neutral = _TransFlagPalette(
    solidBg: Color(0xFFC7C7CC),
    tintBg: Color(0xFFEBEBED),
    bgNormal: Color(0xFFEBEBED),
    bgMatched: Color(0xFFDEDEE2),
    accent: Color(0xFF666666),
    onAccent: Color(0xFF555555),
  );
}
