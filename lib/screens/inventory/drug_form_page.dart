import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../models/drug_model.dart';
import '../../models/medication_purchase.dart';
import '../../services/medication_cost_service.dart';
import '../../utils/currency.dart';
import '../../widgets/app_pickers.dart';
import '../../widgets/branded_toast.dart';
import 'drug_form_widgets.dart';

/// 药物表单的返回结果
class DrugFormResult {
  final Drug drug;
  final MedicationPurchase? firstPurchase;

  const DrugFormResult(this.drug, this.firstPurchase);
}

/// 添加 / 编辑药物表单（整屏页面，左上角返回）
class DrugFormPage extends StatefulWidget {
  final Drug? existingDrug;

  const DrugFormPage({super.key, this.existingDrug});

  static Future<DrugFormResult?> show(
    BuildContext context, {
    Drug? existingDrug,
  }) {
    return Navigator.of(context).push<DrugFormResult>(
      MaterialPageRoute(
        builder: (_) => DrugFormPage(existingDrug: existingDrug),
      ),
    );
  }

  @override
  State<DrugFormPage> createState() => _DrugFormPageState();
}

class _DrugFormPageState extends State<DrugFormPage> {
  final _nameController = TextEditingController();
  final _stockController = TextEditingController();
  final _dosageController = TextEditingController();
  final _intervalValueController = TextEditingController();
  final _doseUnitController = TextEditingController();
  final List<ConversionEntry> _conversions = [];
  bool _showConversions = false;

  bool _showFirstPrice = false;
  final _firstPriceController = TextEditingController();
  final _firstSpecQtyController = TextEditingController();
  final _firstSpecUnitController = TextEditingController();
  final _firstDosesController = TextEditingController();
  bool _firstDosesTouched = false;
  bool _firstPriceIsUnit = false;
  Currency _currency = CurrencyFormat.cny;

  late List<String> _dailyReminderTimes;
  DateTime? _nextDoseTime;
  late IntervalUnit _selectedIntervalUnit;
  bool _isDiscreteMode = false;

  bool get _isEditing => widget.existingDrug != null;
  final _uuid = const Uuid();

  @override
  void initState() {
    super.initState();
    _loadCurrency();
    final existing = widget.existingDrug;
    _nameController.text = existing?.name ?? '';
    _stockController.text = existing?.currentStock.toStringAsFixed(1) ?? '';
    _dosageController.text = existing?.dosage.toStringAsFixed(1) ?? '';
    _doseUnitController.text = existing?.doseUnit ?? '';
    final existingConversions = existing?.specConversions;
    if (existingConversions != null) {
      existingConversions.forEach((unit, factor) {
        _conversions.add(ConversionEntry(unit, _trimNumber(factor)));
      });
    }
    _dailyReminderTimes =
        List<String>.from(existing?.dailyReminderTimes ?? ['08:00', '20:00']);
    _nextDoseTime = existing?.nextDoseTime;
    _selectedIntervalUnit = existing?.intervalUnit ?? IntervalUnit.hours;
    _isDiscreteMode = existing?.dailyReminderTimes.isNotEmpty ?? false;
    _intervalValueController.text =
        existing != null ? existing.intervalValue.toString() : '12';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _stockController.dispose();
    _dosageController.dispose();
    _intervalValueController.dispose();
    _doseUnitController.dispose();
    for (final c in _conversions) {
      c.dispose();
    }
    _firstPriceController.dispose();
    _firstSpecQtyController.dispose();
    _firstSpecUnitController.dispose();
    _firstDosesController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    final stock = double.tryParse(_stockController.text.trim());
    final dosage = double.tryParse(_dosageController.text.trim());

    if (name.isEmpty) {
      BrandedToast.error(context, '请输入药物名称');
      return;
    }
    if (stock == null || stock < 0) {
      BrandedToast.error(context, '请输入有效的库存数量');
      return;
    }
    if (dosage == null || dosage <= 0) {
      BrandedToast.error(context, '请输入有效的每次剂量');
      return;
    }

    if (_firstPriceTyped) {
      if (_firstTotalPrice == null) {
        BrandedToast.error(context, '「按单价」模式下请先填写有效的规格数量');
        return;
      }
      final firstDoses = _firstDoses;
      if (firstDoses == null || firstDoses <= 0) {
        BrandedToast.error(context, '请填写「这份够用几次」（需大于 0）');
        return;
      }
    }

    if (_isDiscreteMode) {
      if (_dailyReminderTimes.isEmpty) {
        BrandedToast.error(context, '请至少添加一个提醒时间');
        return;
      }
      final drug = Drug(
        id: widget.existingDrug?.id ?? _uuid.v4(),
        name: name,
        currentStock: stock,
        dosage: dosage,
        intervalValue: 24,
        intervalUnit: IntervalUnit.hours,
        nextDoseTime: _nextDoseTime,
        dailyReminderTimes: List<String>.from(_dailyReminderTimes),
        reminderEnabled: widget.existingDrug?.reminderEnabled ?? true,
        doseUnit: _collectDoseUnit(),
        specConversions: _collectConversions(),
      );
      if (drug.nextDoseTime == null) {
        drug.setNextDoseTime(drug.calculateNextDoseTime(DateTime.now()));
      }
      Navigator.pop(context, _buildResult(drug, stock));
    } else {
      final intervalVal = int.tryParse(_intervalValueController.text.trim());
      if (intervalVal == null || intervalVal <= 0) {
        BrandedToast.error(context, '请输入有效的间隔数值');
        return;
      }
      final drug = Drug(
        id: widget.existingDrug?.id ?? _uuid.v4(),
        name: name,
        currentStock: stock,
        dosage: dosage,
        intervalValue: intervalVal,
        intervalUnit: _selectedIntervalUnit,
        nextDoseTime: _nextDoseTime,
        dailyReminderTimes: [],
        reminderEnabled: widget.existingDrug?.reminderEnabled ?? true,
        doseUnit: _collectDoseUnit(),
        specConversions: _collectConversions(),
      );
      if (drug.nextDoseTime == null) {
        drug.setNextDoseTime(drug.calculateNextDoseTime(DateTime.now()));
      }
      Navigator.pop(context, _buildResult(drug, stock));
    }
  }

  String? _collectDoseUnit() {
    final u = _doseUnitController.text.trim();
    return u.isEmpty ? null : u;
  }

  Map<String, double>? _collectConversions() {
    final map = <String, double>{};
    for (final e in _conversions) {
      final unit = e.unit.text.trim();
      final factor = double.tryParse(e.factor.text.trim());
      if (unit.isEmpty || factor == null || !factor.isFinite || factor <= 0) {
        continue;
      }
      map[unit] = factor;
    }
    return map.isEmpty ? null : map;
  }

  static String _trimNumber(double v) {
    if (v == v.roundToDouble() && v.abs() < 1e9) {
      return v.toInt().toString();
    }
    return v
        .toStringAsFixed(4)
        .replaceAll(RegExp(r'0+$'), '')
        .replaceAll(RegExp(r'\.$'), '');
  }

  Future<void> _loadCurrency() async {
    final c = await CurrencyFormat.current();
    if (!mounted) return;
    setState(() => _currency = c);
  }

  double? _num(TextEditingController c) {
    final v = double.tryParse(c.text.trim());
    if (v == null || !v.isFinite) return null;
    return v;
  }

  double? get _firstSpecQty => _num(_firstSpecQtyController);
  double? get _firstDoses => _num(_firstDosesController);

  String? get _firstSpecUnit {
    final t = _firstSpecUnitController.text.trim();
    return t.isEmpty ? null : t;
  }

  double? get _firstTotalPrice {
    final input = _num(_firstPriceController);
    if (input == null) return null;
    if (!_firstPriceIsUnit) return input;
    final qty = _firstSpecQty;
    if (qty == null || qty <= 0) return null;
    return input * qty;
  }

  double? get _firstCostPerDose {
    final price = _firstTotalPrice;
    final doses = _firstDoses;
    if (price == null || doses == null || doses <= 0) return null;
    return price / doses;
  }

  bool get _firstPriceTyped =>
      !_isEditing && _firstPriceController.text.trim().isNotEmpty;

  void _recomputeFirstDoses() {
    if (_firstDosesTouched) return;
    final qty = _firstSpecQty;
    if (qty == null || qty <= 0) {
      _setCtrlText(_firstDosesController, '');
      return;
    }
    final dosage = double.tryParse(_dosageController.text.trim()) ?? 0;

    final auto = MedicationCostService.resolveDosesFrom(
      specQuantity: qty,
      specUnit: _firstSpecUnit,
      doseUnit: _collectDoseUnit(),
      dosage: dosage,
      specConversions: _collectConversions(),
    );

    _setCtrlText(_firstDosesController, _trimNumber(auto ?? qty));
  }

  static void _setCtrlText(TextEditingController c, String text) {
    if (c.text == text) return;
    c.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _applyFirstDoseDivision() {
    final qty = _firstSpecQty;
    final dosage = double.tryParse(_dosageController.text.trim());
    if (qty == null || qty <= 0) {
      BrandedToast.error(context, '请先填写本次规格数量');
      return;
    }
    if (dosage == null || dosage <= 0) {
      BrandedToast.error(context, '请先填写有效的每次剂量');
      return;
    }
    setState(() {
      _firstDosesTouched = true;
      _setCtrlText(_firstDosesController, _trimNumber(qty / dosage));
    });
  }

  DrugFormResult _buildResult(Drug drug, double stock) {
    MedicationPurchase? first;
    if (_firstPriceTyped) {
      final total = _firstTotalPrice;
      final doses = _firstDoses;
      if (total != null && doses != null && doses > 0) {
        first = MedicationPurchase(
          id: _uuid.v4(),
          medicationId: drug.id,
          timestamp: DateTime.now(),
          stockAmount: stock,
          totalPrice: total,
          specQuantity: _firstSpecQty,
          specUnit: _firstSpecUnit,
          doses: doses,
        );
      }
    }
    return DrugFormResult(drug, first);
  }

  Widget _buildConversionSection(bool isDark) {
    final textColor =
        isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333);
    final secondary =
        isDark ? const Color(0xFF8E8E96) : const Color(0xFF8A8A86);

    return Container(
      decoration: BoxDecoration(
        color: isDark ? Colors.black12 : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
        ),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => _showConversions = !_showConversions),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(Icons.swap_horiz_rounded,
                      size: 16, color: Colors.grey.shade500),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '规格换算（进阶·选填）',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                    ),
                  ),
                  Text(
                    _conversions.isEmpty ? '未设置' : '${_conversions.length} 条',
                    style: TextStyle(fontSize: 11, color: secondary),
                  ),
                  Icon(
                    _showConversions
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: Colors.grey.shade500,
                  ),
                ],
              ),
            ),
          ),
          if (_showConversions) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              child: Text(
                '例：1 针 = 5 mg。补货时填「针」即可自动折算出够用几次。',
                style: TextStyle(fontSize: 11, color: secondary, height: 1.4),
              ),
            ),
            for (var i = 0; i < _conversions.length; i++)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                child: Row(
                  children: [
                    Text('1 个',
                        style: TextStyle(fontSize: 12, color: secondary)),
                    const SizedBox(width: 8),
                    Expanded(
                        child: _miniField(_conversions[i].unit, '针', isDark)),
                    const SizedBox(width: 6),
                    Text('=', style: TextStyle(fontSize: 13, color: secondary)),
                    const SizedBox(width: 6),
                    Expanded(
                        child: _miniField(_conversions[i].factor, '5', isDark)),
                    const SizedBox(width: 6),
                    Text(
                      _collectDoseUnit() ?? '单位',
                      style: TextStyle(fontSize: 12, color: secondary),
                    ),
                    IconButton(
                      onPressed: () => setState(() {
                        _conversions.removeAt(i).dispose();
                      }),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      color: Colors.grey.shade500,
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () =>
                      setState(() => _conversions.add(ConversionEntry('', ''))),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('添加换算', style: TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFF5A9B8),
                    side: const BorderSide(color: Color(0xFFF5A9B8)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFirstPriceSection(bool isDark) {
    final textColor =
        isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333);
    final secondary =
        isDark ? const Color(0xFF8E8E96) : const Color(0xFF8A8A86);

    final priceTyped = _firstPriceController.text.trim().isNotEmpty;
    final costText = _firstCostPerDose == null
        ? CurrencyFormat.emptyPlaceholder
        : CurrencyFormat.format(_firstCostPerDose, _currency);

    return Container(
      decoration: BoxDecoration(
        color: isDark ? Colors.black12 : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
        ),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => _showFirstPrice = !_showFirstPrice),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(Icons.payments_outlined,
                      size: 16, color: Colors.grey.shade500),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '首次购入价格（选填）',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                    ),
                  ),
                  Text(
                    priceTyped ? '已填写' : '未填写',
                    style: TextStyle(fontSize: 11, color: secondary),
                  ),
                  Icon(
                    _showFirstPrice
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: Colors.grey.shade500,
                  ),
                ],
              ),
            ),
          ),
          if (_showFirstPrice) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              child: Text(
                '这次买药花了多少钱？留空即可跳过 —— 之后在「补仓」时也能补记。',
                style: TextStyle(fontSize: 11, color: secondary, height: 1.4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: isDark ? Colors.black26 : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    _firstModeOption('按总价', false, secondary),
                    _firstModeOption('按单价', true, secondary),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: _miniField(
                _firstPriceController,
                _firstPriceIsUnit ? '每单位价格，如 1.07' : '总花费，如 30',
                isDark,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Expanded(
                    child: _miniField(
                      _firstSpecQtyController,
                      '规格数量，如 28',
                      isDark,
                      onChanged: (_) {
                        _firstDosesTouched = false;
                        _recomputeFirstDoses();
                        setState(() {});
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _miniField(
                      _firstSpecUnitController,
                      '单位，如 mg / 片 / 针',
                      isDark,
                      onChanged: (_) {
                        _firstDosesTouched = false;
                        _recomputeFirstDoses();
                        setState(() {});
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Expanded(
                    child: _miniField(
                      _firstDosesController,
                      '这份够用几次',
                      isDark,
                      onChanged: (_) {
                        _firstDosesTouched = true;
                        setState(() {});
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 40,
                    child: OutlinedButton.icon(
                      onPressed: _applyFirstDoseDivision,
                      icon: const Icon(Icons.bolt_rounded, size: 14),
                      label: const Text('按剂量折算',
                          style: TextStyle(fontSize: 10)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFF5A9B8),
                        side: const BorderSide(color: Color(0xFFF5A9B8)),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Row(
                children: [
                  Text('单次 ', style: TextStyle(fontSize: 12, color: secondary)),
                  Text(
                    costText,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: priceTyped ? textColor : secondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _firstModeOption(String label, bool isUnit, Color secondary) {
    final selected = _firstPriceIsUnit == isUnit;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _firstPriceIsUnit = isUnit),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFF5A9B8) : Colors.transparent,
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

  Widget _miniField(
    TextEditingController c,
    String hint,
    bool isDark, {
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: c,
      onChanged: onChanged,
      style: const TextStyle(fontSize: 13),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(fontSize: 12, color: Colors.grey.shade500),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        filled: true,
        fillColor: isDark ? Colors.black12 : Colors.white,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          tooltip: '返回',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          _isEditing ? '编辑药物' : '添加药物',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: textColor,
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DrugFilledField(
                    controller: _nameController,
                    label: '药物名称',
                    hint: '如：雌二醇片',
                    isDark: isDark,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: DrugFilledField(
                          controller: _stockController,
                          label: '当前库存',
                          hint: '如：60',
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          isDark: isDark,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DrugFilledField(
                          controller: _dosageController,
                          label: '每次剂量',
                          hint: '如：2',
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          isDark: isDark,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  DrugFilledField(
                    controller: _doseUnitController,
                    label: '剂量单位（选填）',
                    hint: '如：mg / 片 / 针 —— 用于价格折算',
                    isDark: isDark,
                  ),
                  const SizedBox(height: 14),
                  _buildConversionSection(isDark),
                  const SizedBox(height: 14),
                  if (!_isEditing) ...[
                    _buildFirstPriceSection(isDark),
                    const SizedBox(height: 16),
                  ],
                  _buildModeSwitch(isDark: isDark),
                  const SizedBox(height: 16),
                  if (!_isDiscreteMode) _buildCycleSection(isDark: isDark),
                  if (!_isDiscreteMode) const SizedBox(height: 14),
                  _buildNextDoseSection(isDark: isDark),
                  const SizedBox(height: 14),
                  if (_isDiscreteMode) _buildTimeSection(isDark: isDark),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton(
                  onPressed: _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFF5A9B8),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(_isEditing ? '保存更改' : '添加药物'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeSwitch({required bool isDark}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF5A9B8).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isDiscreteMode ? '日内离散模式' : '固定间隔模式',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? const Color(0xFFEDEDF0)
                        : const Color(0xFF333333),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _isDiscreteMode
                      ? '一日多次用药，如每日 08:00、20:00'
                      : '一天一次及以上，按固定间隔重复',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade500,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: _isDiscreteMode,
            onChanged: (val) => setState(() => _isDiscreteMode = val),
            activeThumbColor: const Color(0xFFF5A9B8),
          ),
        ],
      ),
    );
  }

  Widget _buildCycleSection({required bool isDark}) {
    final textColor =
        isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            '给药周期',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade500,
            ),
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF24242C) : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '每',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 72,
                    child: TextField(
                      controller: _intervalValueController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(vertical: 8),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: IntervalUnit.values.map((unit) {
                  final isSelected = unit == _selectedIntervalUnit;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedIntervalUnit = unit),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFFF5A9B8)
                            : (isDark
                                ? const Color(0xFF333338)
                                : Colors.white.withValues(alpha: 0.7)),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFFF5A9B8)
                              : (isDark
                                  ? Colors.grey.shade700
                                  : Colors.grey.shade200),
                        ),
                      ),
                      child: Text(
                        unit.label,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? Colors.white : textColor,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNextDoseSection({required bool isDark}) {
    final textColor =
        isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333);
    final displayText = _nextDoseTime != null
        ? '${_nextDoseTime!.year}/${_nextDoseTime!.month}/${_nextDoseTime!.day}  '
            '${_nextDoseTime!.hour.toString().padLeft(2, '0')}:${_nextDoseTime!.minute.toString().padLeft(2, '0')}'
        : '立即开始';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            '下次给药时间',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade500,
            ),
          ),
        ),
        Material(
          color: isDark ? const Color(0xFF24242C) : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              final date = await AppDatePicker.show(
                context,
                initialDate: _nextDoseTime ?? DateTime.now(),
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
              );
              if (date == null || !mounted) return;
              final time = await AppTimePicker.show(
                context,
                initialTime: _nextDoseTime != null
                    ? TimeOfDay.fromDateTime(_nextDoseTime!)
                    : TimeOfDay.now(),
              );
              if (!mounted || time == null) return;
              setState(() {
                _nextDoseTime = DateTime(
                  date.year,
                  date.month,
                  date.day,
                  time.hour,
                  time.minute,
                );
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    size: 20,
                    color: _nextDoseTime != null
                        ? const Color(0xFFF5A9B8)
                        : Colors.grey.shade400,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      displayText,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: _nextDoseTime != null
                            ? textColor
                            : Colors.grey.shade400,
                      ),
                    ),
                  ),
                  if (_nextDoseTime != null)
                    GestureDetector(
                      onTap: () => setState(() => _nextDoseTime = null),
                      child: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: Colors.grey.shade400,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTimeSection({required bool isDark}) {
    final textColor =
        isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            '每日提醒时间',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade500,
            ),
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF24242C) : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ..._dailyReminderTimes.map((time) {
                    return Chip(
                      label: Text(
                        time,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                      ),
                      deleteIcon: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: Colors.grey.shade400,
                      ),
                      onDeleted: () {
                        setState(() {
                          _dailyReminderTimes.remove(time);
                        });
                      },
                      backgroundColor:
                          const Color(0xFFF5A9B8).withValues(alpha: 0.08),
                      side: BorderSide.none,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    );
                  }),
                  ActionChip(
                    label: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.add_rounded,
                          size: 18,
                          color: Color(0xFFF5A9B8),
                        ),
                        SizedBox(width: 4),
                        Text(
                          '添加提醒时间',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFF5A9B8),
                          ),
                        ),
                      ],
                    ),
                    onPressed: () async {
                      final picked = await AppTimePicker.show(
                        context,
                        initialTime: TimeOfDay.now(),
                      );
                      if (picked != null) {
                        final formatted =
                            '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
                        if (!_dailyReminderTimes.contains(formatted)) {
                          setState(() {
                            _dailyReminderTimes.add(formatted);
                            _dailyReminderTimes.sort((a, b) => a.compareTo(b));
                          });
                        }
                      }
                    },
                    backgroundColor:
                        const Color(0xFFF5A9B8).withValues(alpha: 0.12),
                    side: BorderSide.none,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
