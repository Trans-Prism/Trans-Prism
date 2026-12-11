import 'package:flutter/material.dart';

import '../services/home_module_visibility.dart';
import '../widgets/glass_surface.dart';
import '../widgets/medication_stock_summary.dart';
import 'bra_calculator_page.dart';
import 'hormone_converter_screen.dart';
import 'image_converter_screen.dart';
import 'medical_directory/medical_directory_list_screen.dart';
import 'svg_resource_gallery_screen.dart';
import 'tracker_screen.dart';

/// HomeTab — 首页（纯净版）
class HomeTab extends StatelessWidget {
  final String genderIdentity;
  final String greetingDisplayName;
  final Map<String, bool> moduleVisibility;

  const HomeTab({
    super.key,
    required this.genderIdentity,
    required this.greetingDisplayName,
    required this.moduleVisibility,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333);

    final showGreeting =
        moduleVisibility[HomeModuleVisibility.keyGreeting] ?? true;
    final showMedStock =
        moduleVisibility[HomeModuleVisibility.keyMedStock] ?? true;
    final showPkSim = moduleVisibility[HomeModuleVisibility.keyPkSim] ?? true;
    final showMedicalDirectory =
        moduleVisibility[HomeModuleVisibility.keyMedicalDirectory] ?? true;
    final showSvgLibrary =
        moduleVisibility[HomeModuleVisibility.keySvgLibrary] ?? true;
    final showImageConverter =
        moduleVisibility[HomeModuleVisibility.keyImageConverter] ?? true;
    final showHormoneConverter =
        moduleVisibility[HomeModuleVisibility.keyHormoneConverter] ?? true;
    final showBraCalculator =
        moduleVisibility[HomeModuleVisibility.keyBraCalculator] ?? true;

    final showHrtSection = showMedStock || showPkSim;
    final secondaryColor = isDark ? Colors.white70 : const Color(0xFF8A8A86);

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      children: [
        if (showGreeting) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: 28,
              height: 3,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
          ),
          Text(
            '你好，$greetingDisplayName',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w700,
              color: textColor,
              height: 1.2,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '欢迎回到你的稳态空间',
            style: TextStyle(
              fontSize: 15,
              height: 1.6,
              color: secondaryColor,
            ),
          ),
          const SizedBox(height: 36),
        ],
        if (showHrtSection) ...[
          _buildSectionTitle('HRT 追踪', isDark: isDark),
          const SizedBox(height: 12),
          if (showMedStock) ...[
            const MedicationStockSummary(),
            const SizedBox(height: 12),
          ],
          if (showPkSim)
            _buildPersonalCard(
              context,
              title: '血药浓度模拟',
              subtitle: 'PK 药代动力学测算 · HRT 血药浓度预测',
              icon: Icons.stacked_line_chart_rounded,
              isDark: isDark,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        TrackerScreen(genderIdentity: genderIdentity),
                  ),
                );
              },
            ),
          const SizedBox(height: 28),
        ],
        if (showMedicalDirectory ||
            showSvgLibrary ||
            showImageConverter ||
            showHormoneConverter ||
            showBraCalculator) ...[
          _buildSectionTitle('工具箱', isDark: isDark),
          const SizedBox(height: 12),
          if (showMedicalDirectory)
            _buildPersonalCard(
              context,
              title: '友善医疗名录',
              subtitle: '全国跨性别友善医疗机构',
              icon: Icons.local_hospital_rounded,
              isDark: isDark,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const MedicalDirectoryListScreen(),
                  ),
                );
              },
            ),
          if (showMedicalDirectory &&
              (showSvgLibrary ||
                  showImageConverter ||
                  showHormoneConverter ||
                  showBraCalculator))
            const SizedBox(height: 12),
          if (showSvgLibrary)
            _buildPersonalCard(
              context,
              title: '图解资源 (SVG库)',
              subtitle: '浏览与导出跨性别主题 SVG 图标',
              icon: Icons.photo_library_rounded,
              isDark: isDark,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const SvgResourceGalleryScreen(),
                  ),
                );
              },
            ),
          if (showSvgLibrary &&
              (showImageConverter || showHormoneConverter || showBraCalculator))
            const SizedBox(height: 12),
          if (showImageConverter)
            _buildPersonalCard(
              context,
              title: '图片格式转换',
              subtitle: 'SVG/位图格式互转·分辨率调整',
              icon: Icons.swap_horiz_rounded,
              isDark: isDark,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const ImageConverterScreen(),
                  ),
                );
              },
            ),
          if (showImageConverter && (showHormoneConverter || showBraCalculator))
            const SizedBox(height: 12),
          if (showHormoneConverter)
            _buildPersonalCard(
              context,
              title: '激素换算器',
              subtitle: 'E2/T/PRL 等单位实时双向换算',
              icon: Icons.balance_rounded,
              isDark: isDark,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const HormoneConverterScreen(),
                  ),
                );
              },
            ),
          if (showHormoneConverter && showBraCalculator)
            const SizedBox(height: 12),
          if (showBraCalculator)
            _buildPersonalCard(
              context,
              title: '罩杯计算器',
              subtitle: '基于 MtF.wiki 算法 · 发育记录追踪',
              icon: Icons.straighten_rounded,
              isDark: isDark,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const BraCalculatorPage(),
                  ),
                );
              },
            ),
          const SizedBox(height: 28),
        ],
        const SizedBox(height: 28),
      ],
    );
  }

  Widget _buildSectionTitle(String title, {required bool isDark}) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: isDark ? const Color(0xFF98989E) : const Color(0xFF8E8E93),
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  Widget _buildPersonalCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final secondaryColor = isDark ? Colors.white70 : const Color(0xFF8A8A86);

    return GlassSurface(
      onTap: onTap,
      solidColor: isDark ? const Color(0xFF24242C) : Colors.white,
      borderRadius: 16,
      padding: const EdgeInsets.all(22),
      child: Row(
        children: [
          Icon(icon, size: 24, color: secondaryColor),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                    color: isDark
                        ? const Color(0xFFEDEDF0)
                        : const Color(0xFF333333),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: secondaryColor,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right,
            color: secondaryColor,
            size: 20,
          ),
        ],
      ),
    );
  }
}
