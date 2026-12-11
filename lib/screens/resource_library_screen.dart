import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'resource_library/svg_resource_tab.dart';
import 'resource_library/wiki_list_tab.dart';


/// =============================================================================
/// ResourceLibraryScreen — 资源库主页
///
/// 包含两个 Tab：
///   - 知识库 (Wiki)：原有 WikiListPage 逻辑，展示 MtF.Wiki / FtM.Wiki 等
///   - 图解资源 (SVG)：展示本地内置 SVG 资源的网格列表
/// =============================================================================
class ResourceLibraryScreen extends StatefulWidget {
  final String identity;

  const ResourceLibraryScreen({super.key, required this.identity});

  @override
  State<ResourceLibraryScreen> createState() => _ResourceLibraryScreenState();
}

class _ResourceLibraryScreenState extends State<ResourceLibraryScreen> {
  int _selectedSegment = 0;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333);
    final themeColor = const Color(0xFFF5A9B8);

    // ── 与下方卡片边距完全对齐 (卡片使用 EdgeInsets.all(16)) ──
    const double contentPadding = 16;

    // ── 深色模式配色：极简奢华 ──
    // 底座：比 scaffold 背景略深一点
    final Color segBg =
        isDark ? const Color(0xFF1A1A1E) : const Color(0xFFE8E8ED);
    // 滑块：微凸起质感深灰（绝不使用主题色）
    final Color segThumb = isDark ? const Color(0xFF24242C) : Colors.white;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          '资源库',
          style: TextStyle(color: textColor),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: contentPadding),
            child: SizedBox(
              width: double.infinity,
              child: CupertinoTheme(
                data: CupertinoThemeData(
                  // primaryColor 控制选中文字颜色，不影响 thumbColor
                  primaryColor: themeColor,
                  brightness: isDark ? Brightness.dark : Brightness.light,
                ),
                child: CupertinoSlidingSegmentedControl<int>(
                  groupValue: _selectedSegment,
                  thumbColor: segThumb,
                  backgroundColor: segBg,
                  onValueChanged: (value) {
                    if (value != null) {
                      setState(() => _selectedSegment = value);
                    }
                  },
                  children: <int, Widget>{
                    0: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        '知识库',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: _selectedSegment == 0
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: _selectedSegment == 0
                              ? themeColor
                              : (isDark
                                  ? const Color(0xFF6B6B76)
                                  : const Color(0xFF8E8E93)),
                        ),
                      ),
                    ),
                    1: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        '图解资源',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: _selectedSegment == 1
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: _selectedSegment == 1
                              ? themeColor
                              : (isDark
                                  ? const Color(0xFF6B6B76)
                                  : const Color(0xFF8E8E93)),
                        ),
                      ),
                    ),
                  },
                ),
              ),
            ),
          ),
        ),
      ),
      body: IndexedStack(
        index: _selectedSegment,
        children: [
          WikiListTab(identity: widget.identity),
          const SvgResourceTab(),
        ],
      ),
    );
  }
}

