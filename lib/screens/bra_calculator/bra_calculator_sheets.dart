part of '../bra_calculator_page.dart';

extension _BraCalculatorSheetsExt on _BraCalculatorPageState {
  Widget _buildResultCard(
    BraResult result, {
    required bool isDark,
    required Color cardBg,
    required Color primaryText,
    required Color secondaryText,
    required Color tertiaryText,
    required Color dividerColor,
    required Color brandBlue,
  }) {
    return _isLiquid
        ? _buildResultCardLiquid(
            result,
            isDark: isDark,
            cardBg: cardBg,
            primaryText: primaryText,
            secondaryText: secondaryText,
            tertiaryText: tertiaryText,
            dividerColor: dividerColor,
            brandBlue: brandBlue,
          )
        : _buildResultCardMinimal(
            result,
            isDark: isDark,
            cardBg: cardBg,
            primaryText: primaryText,
            secondaryText: secondaryText,
            tertiaryText: tertiaryText,
            dividerColor: dividerColor,
            brandBlue: brandBlue,
          );
  }

  Widget _buildResultCardMinimal(
    BraResult result, {
    required bool isDark,
    required Color cardBg,
    required Color primaryText,
    required Color secondaryText,
    required Color tertiaryText,
    required Color dividerColor,
    required Color brandBlue,
  }) {
    final privacyBg =
        isDark ? const Color(0xFF24242C) : const Color(0xFFF2F2F7);
    // 简约风：实色卡 + 柔弥散阴影（对照首页/工作台简约卡片：实色 + 圆角 + 阴影，无边框）。
    return Material(
      color: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        padding: const EdgeInsets.all(20),
        child: _buildResultCardContent(
          result: result,
          isDark: isDark,
          primaryText: primaryText,
          secondaryText: secondaryText,
          tertiaryText: tertiaryText,
          dividerColor: dividerColor,
          brandBlue: brandBlue,
          privacyBg: privacyBg,
        ),
      ),
    );
  }

  Widget _buildResultCardLiquid(
    BraResult result, {
    required bool isDark,
    required Color cardBg,
    required Color primaryText,
    required Color secondaryText,
    required Color tertiaryText,
    required Color dividerColor,
    required Color brandBlue,
  }) {
    final privacyBg =
        isDark ? const Color(0xFF24242C) : const Color(0xFFF2F2F7);
    // 毛玻璃：GlassSurface 卡 + 品牌色折射边。
    return GlassSurface(
      solidColor: cardBg,
      borderColor: result.needsBra ? brandBlue : null,
      borderRadius: 16,
      padding: const EdgeInsets.all(20),
      child: _buildResultCardContent(
        result: result,
        isDark: isDark,
        primaryText: primaryText,
        secondaryText: secondaryText,
        tertiaryText: tertiaryText,
        dividerColor: dividerColor,
        brandBlue: brandBlue,
        privacyBg: privacyBg,
      ),
    );
  }

  /// 结果卡片公共内容（两套共用）。
  Widget _buildResultCardContent({
    required BraResult result,
    required bool isDark,
    required Color primaryText,
    required Color secondaryText,
    required Color tertiaryText,
    required Color dividerColor,
    required Color brandBlue,
    required Color privacyBg,
  }) {
    final needsBra = result.needsBra;
    final sizeDisplay = result.fullSize.isNotEmpty ? result.fullSize : '--';
    return Column(
      children: [
        if (needsBra) ...[
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFF5A9B8), Color(0xFFF5A9B8)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Center(
                child: Text(sizeDisplay,
                    style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: Colors.white))),
          ),
          const SizedBox(height: 10),
          Text('中国内衣尺码 (CN)',
              style: TextStyle(fontSize: 12, color: secondaryText)),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (result.usSize.isNotEmpty)
                _capsuleTag('俗称  ${result.usSize}', isDark),
              if (result.usSize.isNotEmpty && result.euSize.isNotEmpty)
                const SizedBox(width: 10),
              if (result.euSize.isNotEmpty)
                _capsuleTag('欧洲  ${result.euSize}', isDark),
            ],
          ),
        ] else ...[
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: const Color(0xFF81C784).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(Icons.eco_rounded,
                size: 36, color: Color(0xFF81C784)),
          ),
          const SizedBox(height: 10),
          Text(result.message ?? '',
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF81C784))),
        ],
        const SizedBox(height: 16),
        Divider(height: 1, thickness: 0.5, color: dividerColor),
        const SizedBox(height: 14),
        _dr('下胸围均值', '${result.underbustAvg.toStringAsFixed(1)} cm',
            primaryText, tertiaryText),
        const SizedBox(height: 8),
        _dr('上胸围均值', '${result.overbustAvg.toStringAsFixed(1)} cm', primaryText,
            tertiaryText),
        const SizedBox(height: 8),
        _dr('胸围差', '${result.difference.toStringAsFixed(1)} cm', primaryText,
            tertiaryText,
            accent: needsBra, accentColor: brandBlue),
        if (needsBra) ...[
          const SizedBox(height: 8),
          _dr('底围（取整）', '${result.bandSize} cm', primaryText, tertiaryText)
        ],
        if (result.message != null && needsBra) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
                color: brandBlue.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8)),
            child: Row(
              children: [
                Icon(Icons.lightbulb_outline, size: 14, color: brandBlue),
                const SizedBox(width: 6),
                Flexible(
                    child: Text(result.message!,
                        style: TextStyle(fontSize: 12, color: brandBlue))),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
              color: privacyBg, borderRadius: BorderRadius.circular(10)),
          child: const Row(
            children: [
              Icon(Icons.lock_outline, size: 13, color: Color(0xFF81C784)),
              SizedBox(width: 8),
              Flexible(
                child: Text('运算及记录均在您的设备本地完成，绝不会收集或上传任何数据。',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF8E8E93))),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _dr(String label, String value, Color primaryText, Color tertiaryText,
      {bool accent = false, Color accentColor = const Color(0xFFF5A9B8)}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: 14, color: tertiaryText)),
        Text(value,
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: accent ? accentColor : primaryText)),
      ],
    );
  }

  Widget _capsuleTag(String text, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF333338) : const Color(0xFFF2F2F7),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.white54 : Colors.black54)),
    );
  }

  // =======================================================================
  // 发育记录 BottomSheet —— 分发
  // =======================================================================
  Future<void> _showGrowthHistory(bool isDark) async {
    final records = await GrowthRecordService.instance.loadRecords();
    if (!mounted) return;

    final bg = isDark ? Colors.black : Colors.grey[50]!;
    final card = isDark ? const Color(0xFF24242C) : Colors.white;
    final text = isDark ? Colors.white : Colors.black;
    final secondary = isDark ? Colors.white54 : Colors.black45;
    const brandBlue = Color(0xFFF5A9B8);

    if (_isLiquid) {
      // 毛玻璃：GlassSheet 包裹。
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: GlassTheme.modalBarrierColor(context),
        builder: (ctx) => GlassSheet(
          title: Text('发育记录',
              style: TextStyle(
                  fontSize: 26, fontWeight: FontWeight.w700, color: text)),
          child: _buildGrowthHistoryList(
            records: records,
            isDark: isDark,
            card: card,
            text: text,
            secondary: secondary,
            brandBlue: brandBlue,
            useGlass: true,
            setSheetState: (_) {},
          ),
        ),
      );
      return;
    }

    // 简约风：实色 Sheet。
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: bg,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return DraggableScrollableSheet(
              initialChildSize: 0.55,
              minChildSize: 0.35,
              maxChildSize: 0.85,
              expand: false,
              builder: (context, scrollController) {
                return SafeArea(
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 6, bottom: 4),
                        child: Center(
                          child: Container(
                            width: 36,
                            height: 5,
                            decoration: BoxDecoration(
                                color: secondary.withValues(alpha: 0.3),
                                borderRadius: BorderRadius.circular(3)),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 8),
                        child: Row(
                          children: [
                            Text('发育记录',
                                style: TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.w700,
                                    color: text)),
                            const Spacer(),
                            if (records.isNotEmpty)
                              _buildClearButton(card, text, secondary,
                                  () async {
                                final confirmed = await _confirmClear(
                                    context, card, text, secondary);
                                if (confirmed == true) {
                                  await GrowthRecordService.instance.clearAll();
                                  setSheetState(() {});
                                }
                              }),
                          ],
                        ),
                      ),
                      Expanded(
                        child: _buildGrowthHistoryList(
                          records: records,
                          isDark: isDark,
                          card: card,
                          text: text,
                          secondary: secondary,
                          brandBlue: brandBlue,
                          useGlass: false,
                          setSheetState: setSheetState,
                          scrollController: scrollController,
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildClearButton(
      Color card, Color text, Color secondary, VoidCallback onPressed) {
    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: onPressed,
      child: Icon(Icons.delete_sweep_outlined, size: 22, color: secondary),
    );
  }

  Future<bool?> _confirmClear(
      BuildContext context, Color card, Color text, Color secondary) {
    return AppDialog.confirm(
      context,
      title: '确认清除',
      message: '清除后无法恢复，确定要删除所有发育记录吗？',
      cancelText: '取消',
      confirmText: '确认清除',
      destructive: true,
    );
  }

  /// 发育记录列表（两套共用，useGlass 控制列表项材质）。
  Widget _buildGrowthHistoryList({
    required List records,
    required bool isDark,
    required Color card,
    required Color text,
    required Color secondary,
    required Color brandBlue,
    required bool useGlass,
    required void Function(VoidCallback) setSheetState,
    ScrollController? scrollController,
  }) {
    if (records.isEmpty) {
      return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.inbox_outlined, size: 48, color: secondary),
        const SizedBox(height: 12),
        Text('还没有测量记录\n开始计算后会自动保存',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: secondary)),
      ]));
    }
    return StatefulBuilder(
      builder: (context, ss) {
        return ListView.builder(
          controller: scrollController,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: records.length,
          itemBuilder: (context, index) {
            final rec = records[index];
            final child = Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                      color: brandBlue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14)),
                  child: Center(
                      child: Text(
                          rec.result.fullSize.isNotEmpty
                              ? rec.result.fullSize
                              : '--',
                          style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFF5A9B8)))),
                ),
                const SizedBox(width: 14),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(rec.formattedDate,
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: text)),
                      const SizedBox(height: 2),
                      Text(
                          '下 ${rec.underbustRelaxed.toStringAsFixed(1)}/${rec.underbustExhaled.toStringAsFixed(1)}  ·  '
                          '上 ${rec.overbustStanding.toStringAsFixed(1)}/${rec.overbust45.toStringAsFixed(1)}/${rec.overbust90.toStringAsFixed(1)}',
                          style: TextStyle(fontSize: 12, color: secondary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                    ])),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  child: Icon(Icons.delete_outline, size: 20, color: secondary),
                  onPressed: () async {
                    await GrowthRecordService.instance
                        .deleteRecord(rec.timestamp);
                    ss(() {});
                  },
                ),
              ]),
            );
            if (useGlass) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlassSurface(
                  solidColor: card,
                  borderRadius: 14,
                  shadow: false,
                  padding: EdgeInsets.zero,
                  child: child,
                ),
              );
            }
            return Container(
              margin: const EdgeInsets.only(bottom: 1),
              color: card,
              child: child,
            );
          },
        );
      },
    );
  }
}
