import 'package:flutter/material.dart';

import '../models/drug_model.dart';
import '../models/medication_purchase.dart';
import '../services/medication_cost_service.dart';
import '../services/medication_service.dart';
import '../services/notification_service.dart';
import '../services/permission_manager.dart';
import '../storage/medication_price_repository.dart';
import '../utils/currency.dart';
import '../widgets/app_dialog.dart';
import '../widgets/battery_optimization_dialog.dart';
import '../widgets/branded_toast.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/medication_card.dart';
import '../widgets/restock_sheet.dart';
import 'inventory/drug_form_page.dart';
import 'medication_cost_screen.dart';
import 'medication_report_export_screen.dart';

/// 药物存量仪表盘与本地用药提醒系统
class InventoryDashboardScreen extends StatefulWidget {
  const InventoryDashboardScreen({super.key});

  @override
  State<InventoryDashboardScreen> createState() =>
      _InventoryDashboardScreenState();
}

class _InventoryDashboardScreenState extends State<InventoryDashboardScreen> {
  List<Drug> _drugs = [];
  bool _isLoading = true;

  /// 成本汇总（供汇总卡与卡片「单次花费」使用）
  MedicationCostSummary? _costSummary;

  /// 当前显示币种（「我的 → 用药成本」可切换；仅换符号不换算汇率）
  Currency _currency = CurrencyFormat.cny;

  final NotificationService _notificationService = NotificationService();
  final MedicationPriceRepository _priceRepo = MedicationPriceRepository();

  @override
  void initState() {
    super.initState();
    _loadDrugs();
    _setupNotificationCallback();
  }

  Future<void> _loadDrugs() async {
    final results = await Future.wait<dynamic>([
      MedicationService.loadAllDrugs(),
      _priceRepo.getAll(),
      CurrencyFormat.current(),
    ]);
    _drugs = results[0] as List<Drug>;
    // 按下次服药时间升序排列（最紧急的在前，未设置的在最后）
    _drugs.sort((a, b) {
      final aTime = a.nextDoseTime;
      final bTime = b.nextDoseTime;
      if (aTime == null && bTime == null) return 0;
      if (aTime == null) return 1;
      if (bTime == null) return -1;
      return aTime.compareTo(bTime);
    });
    if (!mounted) return;

    // ── 价格 / 成本数据（与药物列表解耦；即使为空也不影响药物功能）──
    final purchases = results[1] as List<MedicationPurchase>;
    final currency = results[2] as Currency;
    final summary = MedicationCostService.summarize(_drugs, purchases);

    if (!mounted) return;
    setState(() {
      _costSummary = summary;
      _currency = currency;
      _isLoading = false;
    });
    _rescheduleAllReminders();
    // 加载完成后检查通知权限
    _checkNotificationPermission();
  }

  /// 只重算成本视图（药物列表未变时用，避免重复触发通知权限检查）
  Future<void> _refreshCost() async {
    final purchases = await _priceRepo.getAll();
    if (!mounted) return;
    setState(() {
      _costSummary = MedicationCostService.summarize(_drugs, purchases);
    });
  }

  /// 取某个药物的成本明细（未定价时字段为 null，UI 显示「—」）
  DrugCost? _costFor(Drug drug) {
    final summary = _costSummary;
    if (summary == null) return null;
    for (final c in summary.drugs) {
      if (c.drugId == drug.id) return c;
    }
    return null;
  }

  /// 检查通知权限，未授权时弹出说明对话框
  Future<void> _checkNotificationPermission() async {
    final hasPerm = await _notificationService.hasPermission();
    if (hasPerm) {
      debugPrint('🔔 [TP-Perm] 通知权限已授予');
      return;
    }
    if (!mounted) return;
    debugPrint('🔔 [TP-Perm] 通知权限未授予，弹出说明对话框');
    final granted = await AppDialog.show<bool>(
      context,
      barrierDismissible: false,
      title: '开启用药提醒',
      icon: Icons.notifications_active_rounded,
      iconColor: const Color(0xFFF5A9B8),
      content: const Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Trans Prism 需要通知权限来为您提供本地用药提醒服务。',
            style: TextStyle(fontSize: 14, height: 1.5),
          ),
          SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.check_circle_outline,
                  size: 18, color: Color(0xFFF5A9B8)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  '不授予权限仍可使用药物库存等其他功能',
                  style: TextStyle(fontSize: 13, color: Colors.grey),
                ),
              ),
            ],
          ),
          SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.security_rounded,
                  size: 18, color: Color(0xFF4CAF50)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Trans Prism 是非盈利软件，绝不会推送任何广告或垃圾信息',
                  style: TextStyle(fontSize: 13, color: Colors.grey),
                ),
              ),
            ],
          ),
        ],
      ),
      actions: const [
        AppDialogAction<bool>(
          label: '暂不开启',
          value: false,
        ),
        AppDialogAction<bool>(
          label: '允许通知',
          value: true,
          isPrimary: true,
        ),
      ],
    );
    if (granted == true && mounted) {
      await _notificationService.requestPermission();
    }
  }

  Future<void> _saveDrugs() async {
    await MedicationService.saveAllDrugs(_drugs);
  }

  void _setupNotificationCallback() {
    // 通知回调：用户从通知栏点击"已服药"
    // 此处无 UI，直接通过 MedicationService 执行纯数据操作
    _notificationService.onDoseRecorded = (drugId) async {
      debugPrint('💊 [TP-Dash] ========== onDoseRecorded(通知) ==========');
      debugPrint('💊 [TP-Dash] drugId=$drugId');

      await MedicationService.executeMedicationDose(drugId);

      // 重新加载最新数据更新 UI
      await _loadDrugs();
      debugPrint('💊 [TP-Dash] ========== onDoseRecorded 完成 ==========');
    };

    _notificationService.onSnoozeRequested = (drugId) async {
      final drugs = await MedicationService.loadAllDrugs();
      final index = drugs.indexWhere((d) => d.id == drugId);
      if (index == -1) return;
      final drug = drugs[index];
      drug.setNextDoseTime(DateTime.now().add(const Duration(minutes: 5)));
      await MedicationService.saveAllDrugs(drugs);
      if (mounted) {
        setState(() {
          _drugs = drugs;
        });
      }
      await _notificationService.scheduleMedicineReminder(drug);
      if (mounted) {
        BrandedToast.success(context, '已设置5分钟后提醒 💊');
      }
    };
  }

  Future<void> _rescheduleAllReminders() async {
    for (final drug in _drugs) {
      await _notificationService.scheduleMedicineReminder(drug);
    }
  }

  Future<void> _addDrug() async {
    final result = await DrugFormPage.show(context);
    if (result == null) return;
    setState(() {
      _drugs.add(result.drug);
    });
    await _saveDrugs();
    await _notificationService.scheduleMedicineReminder(result.drug);
    // 首次添加时若填了价格，补一条价格记录；留空则**完全跳过**（不产生记录）
    final firstPurchase = result.firstPurchase;
    if (firstPurchase != null) {
      await _priceRepo.add(firstPurchase);
    }
    await _refreshCost();
  }

  Future<void> _editDrug(int index) async {
    final drug = _drugs[index];
    final result = await DrugFormPage.show(context, existingDrug: drug);
    if (result == null) return;
    setState(() {
      _drugs[index] = result.drug;
    });
    await _saveDrugs();
    await _notificationService.scheduleMedicineReminder(result.drug);
    await _refreshCost();
  }

  Future<void> _deleteDrug(int index) async {
    final drug = _drugs[index];
    final confirm = await AppDialog.confirm(
      context,
      title: '删除药物',
      message: '确定要删除 "${drug.name}" 吗？',
      confirmText: '删除',
      cancelText: '取消',
      destructive: true,
    );
    if (confirm != true) return;
    setState(() {
      _drugs.removeAt(index);
    });
    await _saveDrugs();
    // 清理该药的价格记录，避免留下孤儿数据（会污染总花费统计）
    await _priceRepo.deleteByDrug(drug.id);
    await _notificationService.cancelDrugReminders(drug.id);
    await _refreshCost();
  }

  Future<void> _toggleReminder(int index, bool enabled) async {
    final drug = _drugs[index];
    setState(() {
      _drugs[index].reminderEnabled = enabled;
    });
    await _saveDrugs();
    if (enabled) {
      // 1. 检查通知权限
      final hasPerm = await _notificationService.hasPermission();
      if (!hasPerm && mounted) {
        await _checkNotificationPermission();
      }

      // 2. 检查电池优化状态，未授权时弹出醒目保活引导
      if (mounted) {
        final permStatuses =
            await PermissionManager().checkPermissionStatuses();
        final batteryOptGranted = permStatuses['battery_optimization'] ?? false;
        if (!batteryOptGranted && mounted) {
          await BatteryOptimizationDialog.show(context);
        }
      }

      // 3. 调度提醒
      await _notificationService.scheduleMedicineReminder(drug);
    } else {
      await _notificationService.cancelDrugReminders(drug.id);
    }
  }

  /// 补货：改用带「价格 / 规格」录入的 `RestockSheet`
  ///
  /// `RestockSheet` 内部完成 `addStock` + `upsertDrug`（含换算表学习）+
  /// 可选的价格记录；此处只负责刷新成本视图与卡片显示。
  Future<void> _addStock(int index) async {
    final drug = _drugs[index];
    final submitted = await RestockSheet.show(context, drug: drug);
    if (submitted != true) return;
    // drug 与列表里是同一实例，currentStock / specConversions 已在面板内就地更新
    setState(() {});
    await _refreshCost();
  }

  // ==================== 主 UI ====================

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333);

    if (_isLoading) {
      return const Scaffold(
        body: LoadingIndicator(),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          '💊 药物存量仪表盘',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: textColor,
          ),
        ),
        actions: [
          // 成本明细入口
          IconButton(
            tooltip: '用药成本',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const MedicationCostScreen(),
                ),
              );
              if (mounted) await _loadDrugs();
            },
          ),
          // 导出记录 PNG 入口（三个模式 × 打码在导出页里选）
          IconButton(
            tooltip: '导出记录图片',
            icon: const Icon(Icons.image_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const MedicationReportExportScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: _drugs.isEmpty ? _buildEmptyState() : _buildContent(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addDrug,
        backgroundColor: const Color(0xFFF5A9B8),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('添加药物'),
      ),
    );
  }

  Widget _buildEmptyState() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.medication_liquid_outlined,
              size: 72,
              color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
            ),
            const SizedBox(height: 16),
            Text(
              '还没有药物记录',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '点击下方按钮添加你的第一种药物\n开始追踪存量与用药提醒',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: isDark ? Colors.grey.shade600 : Colors.grey.shade400,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.tonalIcon(
              onPressed: _addDrug,
              icon: const Icon(Icons.add),
              label: const Text('添加第一种药物'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333);

    double totalStockPercentage = 0;
    int minRunwayDays = 999;

    if (_drugs.isNotEmpty) {
      double totalStock = 0;
      double totalBurn = 0;
      for (final drug in _drugs) {
        totalStock += drug.currentStock;
        totalBurn += drug.dailyBurnRate;
        if (drug.runwayDays < minRunwayDays) {
          minRunwayDays = drug.runwayDays;
        }
      }
      if (totalBurn > 0) {
        final thirtyDayNeed = totalBurn * 30;
        totalStockPercentage = (totalStock / thirtyDayNeed).clamp(0.0, 1.0);
      } else {
        totalStockPercentage = 1.0;
      }
    }

    if (minRunwayDays == 999) minRunwayDays = 0;
    if (_drugs.isEmpty) minRunwayDays = 0;

    return RefreshIndicator(
      onRefresh: _loadDrugs,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          _buildSummaryCard(totalStockPercentage, minRunwayDays),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              '药物清单 (${_drugs.length})',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ),
          ...List.generate(_drugs.length, (i) {
            final drug = _drugs[i];
            return MedicationCard(
              key: ValueKey(drug.id),
              drug: drug,
              cost: _costFor(drug),
              currency: _currency,
              onDoseRecorded: () {
                // 服药成功后重新加载数据
                _loadDrugs();
              },
              onToggleReminder: (enabled) {
                _toggleReminder(i, enabled);
              },
              onEdit: () {
                _editDrug(i);
              },
              onDelete: () {
                _deleteDrug(i);
              },
              onAddStock: () {
                _addStock(i);
              },
            );
          }),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(double percentage, int runwayDays) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333);

    // 成本摘要：仅统计**已定价**药物；未定价的数量必须显式标注出来
    final summary = _costSummary;
    String? costLine;
    if (summary != null && summary.pricedDrugCount > 0) {
      final unpricedNote = summary.unpricedDrugCount > 0
          ? '（不含未设价格的 ${summary.unpricedDrugCount} 种）'
          : '';
      costLine =
          '月预计 ${CurrencyFormat.format(summary.totalMonthlyCost, _currency)}'
          ' ｜ 库存估值 ${CurrencyFormat.format(summary.totalStockValue, _currency)}'
          '$unpricedNote';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF24242C) : Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.3 : 0.04),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            height: 84,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 84,
                  height: 84,
                  child: CircularProgressIndicator(
                    value: percentage,
                    strokeWidth: 7,
                    backgroundColor: Colors.grey.shade200,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFFF5A9B8),
                    ),
                  ),
                ),
                Text(
                  '${(percentage * 100).toInt()}%',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 24),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '安全续航',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade500,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$runwayDays',
                      style: TextStyle(
                        fontSize: 44,
                        fontWeight: FontWeight.w900,
                        color:
                            runwayDays <= 3 ? Colors.red.shade400 : textColor,
                        height: 1.0,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        '天',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  runwayDays <= 3 ? '⚠️ 库存紧张，请及时补仓' : '你的稳态库存量充足',
                  style: TextStyle(
                    fontSize: 12,
                    color: runwayDays <= 3
                        ? Colors.red.shade400
                        : Colors.grey.shade400,
                  ),
                ),
                if (costLine != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    costLine,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.4,
                      color: Colors.grey.shade500,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

