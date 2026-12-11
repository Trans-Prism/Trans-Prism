import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/glass_theme.dart';
import '../widgets/glass_surface.dart';
import '../utils/hormone_converter_logic.dart';

part 'hormone_converter/hormone_converter_widgets.dart';

/// 激素换算器页面
///
/// 支持双向实时绑定：输入任意一侧自动换算另一侧。
/// 参考范围卡片采用「全场焦点高亮」方案：
///   命中卡片 → 固态品牌色背景 + 1.02x 缩放 + 深度阴影 (Pop)
///   未命中卡片（有命中时）→ 灰度化/背景化 (Dim)
///   未命中卡片（无命中时）→ 常态微光背景 (Normal)
///
/// 双风格：简约风（实色 Container）/ 毛玻璃（GlassSurface）按当前主题切换。
///
/// 色彩符号系统基于跨性别旗帜：
///   MtF → Pastel Pink (#F5A9B8)    FtM → Pastel Blue (#5BCEFA)
///   NB  → Off-white  (#EBEBED)
class HormoneConverterScreen extends StatefulWidget {
  const HormoneConverterScreen({super.key});

  @override
  State<HormoneConverterScreen> createState() => _HormoneConverterScreenState();
}

class _HormoneConverterScreenState extends State<HormoneConverterScreen> {
  // ---- 当前选中的激素 ----
  late HormoneType _selectedHormone;

  // ---- 单位选择 ----
  late String _fromUnit;
  late String _toUnit;

  // ---- 输入控制器 ----
  final TextEditingController _fromController = TextEditingController();
  final TextEditingController _toController = TextEditingController();

  // ---- 焦点追踪 ----
  final FocusNode _fromFocus = FocusNode();
  final FocusNode _toFocus = FocusNode();
  bool _fromFocused = false;
  bool _toFocused = false;

  // ---- 换算结果缓存 ----
  ConversionResult? _fromResult;
  ConversionResult? _toResult;

  // ---- 当前风格（build 顶部缓存，供子 builder 复用）----
  bool _isLiquid = false;

  @override
  void initState() {
    super.initState();
    _selectedHormone = getHormoneById(defaultHormoneId)!;
    final defaults = getDefaultUnits(_selectedHormone);
    _fromUnit = defaults.fromUnit;
    _toUnit = defaults.toUnit;

    _fromFocus.addListener(_onFromFocusChange);
    _toFocus.addListener(_onToFocusChange);
  }

  @override
  void dispose() {
    _fromFocus.removeListener(_onFromFocusChange);
    _toFocus.removeListener(_onToFocusChange);
    _fromController.dispose();
    _toController.dispose();
    _fromFocus.dispose();
    _toFocus.dispose();
    super.dispose();
  }

  void _onFromFocusChange() {
    if (mounted && _fromFocused != _fromFocus.hasFocus) {
      setState(() => _fromFocused = _fromFocus.hasFocus);
    }
  }

  void _onToFocusChange() {
    if (mounted && _toFocused != _toFocus.hasFocus) {
      setState(() => _toFocused = _toFocus.hasFocus);
    }
  }

  // -----------------------------------------------------------------------
  // 激素切换
  // -----------------------------------------------------------------------
  void _selectHormone(HormoneType hormone) {
    if (hormone.id == _selectedHormone.id) return;

    setState(() {
      _selectedHormone = hormone;
      final defaults = getDefaultUnits(hormone);
      _fromUnit = defaults.fromUnit;
      _toUnit = defaults.toUnit;
      _fromController.clear();
      _toController.clear();
      _fromResult = null;
      _toResult = null;
    });
  }

  // -----------------------------------------------------------------------
  // 双向换算逻辑
  // -----------------------------------------------------------------------
  void _onFromChanged(String value) {
    if (value.isEmpty) {
      setState(() {
        _toController.clear();
        _fromResult = null;
        _toResult = null;
      });
      return;
    }

    final result = performConversion(
      value,
      _fromUnit,
      _toUnit,
      _selectedHormone.id,
    );

    setState(() {
      _fromResult = performConversion(
        value,
        _fromUnit,
        _fromUnit,
        _selectedHormone.id,
      );
      _toResult = result;
      if (result.isValid && !_toFocus.hasFocus) {
        _toController.text = formatValue(result.value);
      }
    });
  }

  void _onToChanged(String value) {
    if (value.isEmpty) {
      setState(() {
        _fromController.clear();
        _fromResult = null;
        _toResult = null;
      });
      return;
    }

    final result = performConversion(
      value,
      _toUnit,
      _fromUnit,
      _selectedHormone.id,
    );

    setState(() {
      _toResult = performConversion(
        value,
        _toUnit,
        _toUnit,
        _selectedHormone.id,
      );
      _fromResult = result;
      if (result.isValid && !_fromFocus.hasFocus) {
        _fromController.text = formatValue(result.value);
      }
    });
  }

  // -----------------------------------------------------------------------
  // 单位下拉切换
  // -----------------------------------------------------------------------
  void _onFromUnitChanged(String newUnit) {
    if (newUnit == _fromUnit) return;
    final currentText = _fromController.text;
    setState(() => _fromUnit = newUnit);
    if (currentText.isNotEmpty) _onFromChanged(currentText);

    if (areUnitsEquivalent(_selectedHormone, newUnit, _toUnit)) {
      for (final u in _selectedHormone.units) {
        if (!areUnitsEquivalent(_selectedHormone, newUnit, u.symbol)) {
          setState(() => _toUnit = u.symbol);
          if (currentText.isNotEmpty) _onFromChanged(currentText);
          break;
        }
      }
    }
  }

  void _onToUnitChanged(String newUnit) {
    if (newUnit == _toUnit) return;
    final currentText = _toController.text;
    setState(() => _toUnit = newUnit);
    if (currentText.isNotEmpty) _onToChanged(currentText);

    if (areUnitsEquivalent(_selectedHormone, newUnit, _fromUnit)) {
      for (final u in _selectedHormone.units) {
        if (!areUnitsEquivalent(_selectedHormone, newUnit, u.symbol)) {
          setState(() => _fromUnit = u.symbol);
          if (currentText.isNotEmpty) _onToChanged(currentText);
          break;
        }
      }
    }
  }

  // -----------------------------------------------------------------------
  // 互换 from/to
  // -----------------------------------------------------------------------
  void _swapUnits() {
    final fromText = _fromController.text;
    final toText = _toController.text;

    setState(() {
      final tempUnit = _fromUnit;
      _fromUnit = _toUnit;
      _toUnit = tempUnit;

      _fromController.text = toText;
      _toController.text = fromText;

      final tempResult = _fromResult;
      _fromResult = _toResult;
      _toResult = tempResult;
    });
  }

  // -----------------------------------------------------------------------
  // Build
  // -----------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    _isLiquid = GlassTheme.of(context).isEnabled;
    return Scaffold(
      // 简约风背景 0xFFF9F8F6（暖白）；毛玻璃背景 0xFFF2F2F7（iOS grouped）。
      backgroundColor: isDark
          ? const Color(0xFF1C1C1A)
          : (_isLiquid ? const Color(0xFFF2F2F7) : const Color(0xFFF9F8F6)),
      appBar: AppBar(
        title: Text(
          '激素换算器',
          style: TextStyle(
              fontWeight: FontWeight.w800,
              color:
                  isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333)),
        ),
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHormoneChips(),
              const SizedBox(height: 20),
              _buildConversionSection(),
              const SizedBox(height: 24),
              _buildReferenceRanges(),
              const SizedBox(height: 36),
              _buildAttribution(),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  // =======================================================================
  // 激素 Chips —— 分发
  // =======================================================================
  Widget _buildHormoneChips() {
    return _isLiquid ? _buildHormoneChipsLiquid() : _buildHormoneChipsMinimal();
  }

  Widget _buildHormoneChipsMinimal() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: hormones.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final hormone = hormones[index];
          final isSelected = hormone.id == _selectedHormone.id;
          // 简约风：实色胶囊，选中=深底白字，未选=透明灰字，无边框（对照工作台分类药丸）。
          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _selectHormone(hormone),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected
                      ? (isDark
                          ? const Color(0xFFEDEDF0)
                          : const Color(0xFF333333))
                      : (isDark
                          ? const Color(0xFF2A2A28)
                          : const Color(0xFFF0EFEC)),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  hormone.name,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected
                        ? (isDark ? const Color(0xFF333333) : Colors.white)
                        : const Color(0xFF8E8E93),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHormoneChipsLiquid() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: hormones.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final hormone = hormones[index];
          final isSelected = hormone.id == _selectedHormone.id;
          // 毛玻璃：GlassSurface 药丸，选中=品牌色半透 + 折射边。
          return GlassSurface(
            onTap: () => _selectHormone(hormone),
            solidColor: isSelected
                ? (isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333))
                : Colors.transparent,
            borderRadius: 18,
            shadow: false,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              hormone.name,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected
                    ? (isDark ? const Color(0xFF333333) : Colors.white)
                    : const Color(0xFF8E8E93),
              ),
            ),
          );
        },
      ),
    );
  }

  // =======================================================================
  // 换算输入区 —— 分发
  // =======================================================================
  Widget _buildConversionSection() {
    return Column(
      children: [
        _buildInputBlock(
          label: '输入',
          controller: _fromController,
          focusNode: _fromFocus,
          isFocused: _fromFocused,
          unit: _fromUnit,
          onChanged: _onFromChanged,
          onUnitChanged: _onFromUnitChanged,
        ),
        const SizedBox(height: 8),
        _buildSwapButton(),
        const SizedBox(height: 8),
        _buildInputBlock(
          label: '输出',
          controller: _toController,
          focusNode: _toFocus,
          isFocused: _toFocused,
          unit: _toUnit,
          onChanged: _onToChanged,
          onUnitChanged: _onToUnitChanged,
        ),
      ],
    );
  }

  Widget _buildSwapButton() {
    if (_isLiquid) {
      // 毛玻璃：GlassSurface 圆形玻璃按钮。
      return Center(
        child: GlassSurface(
          onTap: _swapUnits,
          solidColor: const Color(0xFFE5E5EA),
          borderRadius: 14,
          shadow: false,
          padding: EdgeInsets.zero,
          child: const SizedBox(
            width: 36,
            height: 28,
            child: Icon(
              Icons.swap_vert_rounded,
              size: 18,
              color: Color(0xFF6B6B76),
            ),
          ),
        ),
      );
    }
    // 简约风：实色圆形 Container。
    return Center(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _swapUnits,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 36,
            height: 28,
            decoration: BoxDecoration(
              color: const Color(0xFFE5E5EA),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.swap_vert_rounded,
              size: 18,
              color: Color(0xFF6B6B76),
            ),
          ),
        ),
      ),
    );
  }

  // =======================================================================
  // 输入块 —— 分发
  // =======================================================================
  Widget _buildInputBlock({
    required String label,
    required TextEditingController controller,
    required FocusNode focusNode,
    required bool isFocused,
    required String unit,
    required ValueChanged<String> onChanged,
    required ValueChanged<String> onUnitChanged,
  }) {
    return _isLiquid
        ? _buildInputBlockLiquid(
            label: label,
            controller: controller,
            focusNode: focusNode,
            isFocused: isFocused,
            unit: unit,
            onChanged: onChanged,
            onUnitChanged: onUnitChanged,
          )
        : _buildInputBlockMinimal(
            label: label,
            controller: controller,
            focusNode: focusNode,
            isFocused: isFocused,
            unit: unit,
            onChanged: onChanged,
            onUnitChanged: onUnitChanged,
          );
  }

  Widget _buildInputBlockMinimal({
    required String label,
    required TextEditingController controller,
    required FocusNode focusNode,
    required bool isFocused,
    required String unit,
    required ValueChanged<String> onChanged,
    required ValueChanged<String> onUnitChanged,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333);
    // 简约风：实色圆角块（对照首页/工作台简约卡片：实色 + 圆角 + 柔弥散阴影，无边框）。
    // 焦点态用更浅底色区分，不引入边框。
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
        decoration: BoxDecoration(
          // 配色对照首页/工作台简约卡片：卡片白底/0xFF24242C；焦点态用工作台搜索底色区分。
          color: isFocused
              ? (isDark ? const Color(0xFF2A2A28) : const Color(0xFFF0EFEC))
              : (isDark ? const Color(0xFF24242C) : Colors.white),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: _buildInputBlockContent(
          label: label,
          controller: controller,
          focusNode: focusNode,
          onChanged: onChanged,
          textColor: textColor,
          unit: unit,
          onUnitChanged: onUnitChanged,
        ),
      ),
    );
  }

  Widget _buildInputBlockLiquid({
    required String label,
    required TextEditingController controller,
    required FocusNode focusNode,
    required bool isFocused,
    required String unit,
    required ValueChanged<String> onChanged,
    required ValueChanged<String> onUnitChanged,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333);
    // 毛玻璃：GlassSurface 子表面，焦点态品牌色折射边。
    return GlassSurface(
      solidColor: isFocused
          ? (isDark ? const Color(0xFF2A2A28) : const Color(0xFFF0EFEC))
          : (isDark ? const Color(0xFF24242C) : Colors.white),
      borderColor: isFocused ? const Color(0xFFF5A9B8) : null,
      borderRadius: 20,
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
      child: _buildInputBlockContent(
        label: label,
        controller: controller,
        focusNode: focusNode,
        onChanged: onChanged,
        textColor: textColor,
        unit: unit,
        onUnitChanged: onUnitChanged,
      ),
    );
  }

  /// 输入块公共内容（两套风格共用：标签 + TextField + 单位下拉）。
  Widget _buildInputBlockContent({
    required String label,
    required TextEditingController controller,
    required FocusNode focusNode,
    required ValueChanged<String> onChanged,
    required Color textColor,
    required String unit,
    required ValueChanged<String> onUnitChanged,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isDark ? const Color(0xFF8E8E96) : const Color(0xFF8E8E93),
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                onChanged: onChanged,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                ],
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  height: 1.15,
                ),
                decoration: const InputDecoration(
                  hintText: '请输入数值',
                  hintStyle: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF999999),
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  isDense: true,
                  isCollapsed: true,
                ),
              ),
            ),
            const SizedBox(width: 4),
            _buildUnitDropdown(
              currentUnit: unit,
              onChanged: onUnitChanged,
            ),
          ],
        ),
      ],
    );
  }

  // =======================================================================
  // 单位下拉 —— 分发 (扩展方法位于 hormone_converter_widgets.dart)
  // =======================================================================
}
