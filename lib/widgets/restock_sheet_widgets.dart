part of 'restock_sheet.dart';

extension _RestockSheetWidgetsExt on _RestockSheetState {
  Widget _buildPriceSection(bool isDark, Color textColor, Color secondary) {
    final priceTyped = _priceController.text.trim().isNotEmpty;
    final singleCostText = _costPerDose == null
        ? CurrencyFormat.emptyPlaceholder
        : CurrencyFormat.format(_costPerDose, _currency);
    final unitPriceText = _unitPrice == null
        ? null
        : CurrencyFormat.formatWithUnit(_unitPrice, _currency, _specUnit);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF5A9B8).withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.payments_outlined,
                  size: 16, color: Color(0xFFF5A9B8)),
              const SizedBox(width: 6),
              Text(
                '价格与规格',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
              const Spacer(),
              Text(
                '选填 · 可整段留空',
                style: TextStyle(fontSize: 11, color: secondary),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 录入方式：总价 / 单价
          _buildEntryModeToggle(isDark, secondary),
          const SizedBox(height: 12),

          // 本次花费
          _label(
            _entryMode == _PriceEntryMode.total ? '本次花费' : '每单位价格',
            secondary,
          ),
          const SizedBox(height: 6),
          _textField(
            controller: _priceController,
            isDark: isDark,
            hint: _entryMode == _PriceEntryMode.total ? '如：30' : '如：1.07',
            suffix: '元',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) {
              if (mounted) _updateState(() {});
            },
          ),
          const SizedBox(height: 12),

          // 本次规格：数量 + 单位
          _label('本次规格', secondary),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: _textField(
                  controller: _specQtyController,
                  isDark: isDark,
                  hint: '如：28 / 14 / 1',
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: _onSpecQtyChanged,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 4,
                child: _textField(
                  controller: _specUnitController,
                  isDark: isDark,
                  hint: 'mg / 片 / 针',
                  unitPicker: true,
                  onChanged: _onSpecUnitChanged,
                ),
              ),
            ],
          ),

          if (_needsConversion) ...[
            const SizedBox(height: 10),
            _buildConversionLearner(isDark, textColor, secondary),
          ],

          const SizedBox(height: 12),

          // 这份够用 N 次
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label('这份够用', secondary),
                    const SizedBox(height: 6),
                    _textField(
                      controller: _dosesController,
                      isDark: isDark,
                      hint: '如：14',
                      suffix: '次',
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      onChanged: (_) => _onDosesManuallyEdited(),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 46,
                child: OutlinedButton.icon(
                  onPressed: _applyDoseDivision,
                  icon: const Icon(Icons.bolt_rounded, size: 16),
                  label: Text(
                    '按剂量 ${widget.drug.dosage.toStringAsFixed(1)} 折算',
                    style: const TextStyle(fontSize: 11),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFF5A9B8),
                    side: const BorderSide(color: Color(0xFFF5A9B8)),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),

          // 推导过程回显 —— 让错值当场暴露
          if (_specQty != null && _specQty! > 0) ...[
            const SizedBox(height: 8),
            Text(
              _derivationText(),
              style: TextStyle(fontSize: 11, color: secondary, height: 1.4),
            ),
          ],

          const SizedBox(height: 10),
          Divider(
            height: 1,
            color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
          ),
          const SizedBox(height: 10),

          // 实时结果
          Row(
            children: [
              Text('单次 ', style: TextStyle(fontSize: 12, color: secondary)),
              Text(
                singleCostText,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: priceTyped ? textColor : secondary,
                ),
              ),
              if (unitPriceText != null) ...[
                Text(' ｜ ',
                    style: TextStyle(fontSize: 12, color: secondary)),
                Text(
                  unitPriceText,
                  style: TextStyle(fontSize: 12, color: secondary),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  /// 回显推导过程，例如「28 mg ÷ 5.0 mg/次 = 5.6 次」
  String _derivationText() {
    final qty = _specQty!;
    final unit = _specUnit;
    final doseUnit = widget.drug.doseUnit;
    final dosage = widget.drug.dosage;
    final doses = _doses;

    final qtyText = _RestockSheetState._formatDoses(qty);
    final specText = unit == null ? qtyText : '$qtyText $unit';

    if (doseUnit != null && unit != null && unit != doseUnit) {
      final c = widget.drug.specConversions?[unit];
      if (c != null) {
        return '$specText × $c $doseUnit/$unit ÷ ${dosage.toStringAsFixed(1)} $doseUnit/次'
            '${doses != null ? ' = ${_RestockSheetState._formatDoses(doses)} 次' : ''}';
      }
    }
    if (unit != null && (doseUnit == null || unit == doseUnit)) {
      return '$specText ÷ ${dosage.toStringAsFixed(1)} $doseUnit/次'
          '${doses != null ? ' = ${_RestockSheetState._formatDoses(doses)} 次' : ''}';
    }
    return '本次量按 ${doses != null ? _RestockSheetState._formatDoses(doses) : '?'} 次计';
  }

  Widget _buildEntryModeToggle(bool isDark, Color secondary) {
    Widget option(String label, _PriceEntryMode mode) {
      final selected = _entryMode == mode;
      return Expanded(
        child: GestureDetector(
          onTap: () => _updateState(() => _entryMode = mode),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: selected
                  ? const Color(0xFFF5A9B8)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? Colors.white : secondary,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: isDark ? Colors.black26 : Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          option('按总价', _PriceEntryMode.total),
          option('按单价', _PriceEntryMode.unit),
        ],
      ),
    );
  }

  /// 未知规格单位时就地学习换算
  Widget _buildConversionLearner(
      bool isDark, Color textColor, Color secondary) {
    final unit = _specUnit ?? '';
    final doseUnitLabel = widget.drug.doseUnit ?? '剂量单位';
    final needDoseUnitName =
        widget.drug.doseUnit == null || widget.drug.doseUnit!.trim().isEmpty;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark ? Colors.black26 : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF5A9B8).withOpacity(0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '第一次见到「$unit」，它等于多少 $doseUnitLabel？',
            style: TextStyle(fontSize: 11, color: secondary),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text('1 $unit =',
                  style: TextStyle(fontSize: 12, color: textColor)),
              const SizedBox(width: 8),
              Expanded(
                child: _textField(
                  controller: _conversionController,
                  isDark: isDark,
                  hint: '如：5',
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                ),
              ),
              if (needDoseUnitName) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: _textField(
                    controller: _doseUnitNameController,
                    isDark: isDark,
                    hint: '单位名，如 mg',
                  ),
                ),
              ],
              const SizedBox(width: 8),
              SizedBox(
                height: 44,
                child: FilledButton(
                  onPressed: _applyLearnedConversion,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFF5A9B8),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('折算', style: TextStyle(fontSize: 12)),
                ),
              ),
            ],
          ),
          Row(
            children: [
              Checkbox(
                value: _rememberConversion,
                activeColor: const Color(0xFFF5A9B8),
                onChanged: (v) =>
                    _updateState(() => _rememberConversion = v ?? false),
              ),
              Expanded(
                child: Text(
                  '记住这次换算（下次自动折算）',
                  style: TextStyle(fontSize: 11, color: secondary),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ──────── 基础小组件 ────────

  Widget _label(String text, Color color) => Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      );

  Widget _infoRow({
    required IconData icon,
    required String label,
    required String value,
    required Color valueColor,
  }) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey.shade400),
        const SizedBox(width: 8),
        Text(label, style: TextStyle(fontSize: 13, color: Colors.grey.shade500)),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required bool isDark,
    String? hint,
    String? suffix,
    TextInputType? keyboardType,
    bool unitPicker = false,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      onChanged: onChanged,
      style: const TextStyle(fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(fontSize: 13, color: Colors.grey.shade500),
        suffixText: suffix,
        suffixStyle: TextStyle(fontSize: 12, color: Colors.grey.shade500),
        suffixIcon: unitPicker
            ? PopupMenuButton<String>(
                icon: const Icon(Icons.arrow_drop_down, size: 20),
                tooltip: '选择单位',
                onSelected: (v) {
                  controller.text = v;
                  _onSpecUnitChanged(v);
                },
                itemBuilder: (_) => _RestockSheetState._unitPresets
                    .map((u) => PopupMenuItem<String>(
                          value: u,
                          height: 40,
                          child: Text(u, style: const TextStyle(fontSize: 13)),
                        ))
                    .toList(),
              )
            : null,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: isDark ? Colors.black12 : Colors.white,
      ),
    );
  }
}
