import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz_data;

import '../models/drug_model.dart';
import 'medication_service.dart';

// =============================================================================
// NotificationService 单例 — Chronos 通知引擎
// =============================================================================
///
class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  /// 主用药提醒通知渠道（高重要性，响铃+震动+锁屏可见）
  static const String reminderChannelId = 'medication_reminders';
  static const String reminderChannelName = '用药提醒';
  static const String reminderChannelDesc = '按时服用药物的高优先级提醒通知';

  /// 测试通知渠道
  static const String testChannelId = 'medication_reminders_test';
  static const String testChannelName = '用药提醒测试';
  static const String testChannelDesc = '用于验证本地通知与闹钟通道是否正常';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static bool _tzInitialized = false;

  /// 已注册的前台 Timer 兜底表，按通知 ID 去重，防止重复创建导致泄漏或连响
  final Map<int, Timer> _fallbackTimers = {};

  void Function(String drugId)? onDoseRecorded;
  void Function(String drugId)? onSnoozeRequested;

  // ==================== 初始化 ====================

  Future<void> initialize() async {
    debugPrint('🔍 [TP-Debug] NotificationService.initialize() 开始...');
    if (!_tzInitialized) {
      tz_data.initializeTimeZones();
      _tzInitialized = true;
    }
    debugPrint('⏰ [TP-Debug] 时区数据已加载。当前 tz.local 时区: ${tz.local}');

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationResponse,
    );
    await _ensureAndroidChannelsCreated();
    await _handleColdStartLaunch();
    debugPrint('✅ [TP-Debug] 通知插件初始化完成（渠道已预注册，按需调度精确闹钟）。');
  }

  /// 在 Android 8+ 预建高重要性通知渠道，防止国产系统默认降级/静音折叠。
  Future<void> _ensureAndroidChannelsCreated() async {
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return;
    try {
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          reminderChannelId,
          reminderChannelName,
          description: reminderChannelDesc,
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          audioAttributesUsage: AudioAttributesUsage.alarm,
        ),
      );
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          testChannelId,
          testChannelName,
          description: testChannelDesc,
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          audioAttributesUsage: AudioAttributesUsage.alarm,
        ),
      );
    } catch (e) {
      debugPrint('⚠️ [TP-Debug] 预建通知渠道失败(非致命): $e');
    }
  }

  Future<void> _handleColdStartLaunch() async {
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      final response = details?.notificationResponse;
      if (details != null &&
          details.didNotificationLaunchApp &&
          response != null) {
        debugPrint(
            '🚀 [TP-Debug] 冷启动来自通知点击: action=${response.actionId}, payload=${response.payload}');
        _onNotificationResponse(response);
      }
    } catch (e) {
      debugPrint('⚠️ [TP-Debug] 读取冷启动通知详情失败: $e');
    }
  }

  void _onNotificationResponse(NotificationResponse response) {
    debugPrint(
        '🔍 [TP-Debug] 通知响应: actionId="${response.actionId}", payload="${response.payload}"');
    final drugId = response.payload;
    if (drugId == null || drugId.isEmpty) return;
    switch (response.actionId) {
      case 'take_dose':
        debugPrint('💊 [TP-Debug] 用户点击「已服药」, drugId=$drugId');
        if (onDoseRecorded != null) {
          onDoseRecorded!.call(drugId);
        } else {
          unawaited(_fallbackRecordDose(drugId));
        }
        break;
      case 'snooze_5min':
        debugPrint('⏰ [TP-Debug] 用户点击「5分钟后提醒」, drugId=$drugId');
        if (onSnoozeRequested != null) {
          onSnoozeRequested!.call(drugId);
        } else {
          unawaited(_fallbackSnooze(drugId));
        }
        break;
      default:
        debugPrint('💊 [TP-Debug] 用户点击通知主体, drugId=$drugId');
        if (onDoseRecorded != null) {
          onDoseRecorded!.call(drugId);
        } else {
          unawaited(_fallbackRecordDose(drugId));
        }
        break;
    }
  }

  Future<void> _fallbackRecordDose(String drugId) async {
    try {
      await MedicationService.executeMedicationDose(drugId);
    } catch (e) {
      debugPrint('⚠️ [TP-Debug] 冷启动兜底记录服药失败: $e');
    }
  }

  Future<void> _fallbackSnooze(String drugId) async {
    try {
      final drugs = await MedicationService.loadAllDrugs();
      final idx = drugs.indexWhere((d) => d.id == drugId);
      final name = idx != -1 ? drugs[idx].name : '药物';
      await scheduleSnoozeReminder(drugId, name);
    } catch (e) {
      debugPrint('⚠️ [TP-Debug] 冷启动兜底延后提醒失败: $e');
    }
  }

  // ==================== 权限 ====================

  Future<bool> requestPermission() async {
    debugPrint('🔍 [TP-Debug] requestPermission() 开始...');
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return true;
    final granted = await androidPlugin.requestNotificationsPermission();
    debugPrint('🔍 [TP-Debug] requestNotificationsPermission 结果: $granted');
    await _requestExactAlarmPermission();
    await _requestFullScreenIntentPermission();
    return granted ?? false;
  }

  Future<void> _requestExactAlarmPermission() async {
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return;
    try {
      await androidPlugin.requestExactAlarmsPermission();
      debugPrint('✅ [TP-Debug] requestExactAlarmsPermission 成功');
    } catch (e) {
      debugPrint('⚠️ [TP-Debug] requestExactAlarmsPermission 异常(非致命): $e');
    }
  }

  /// 全屏通知权限（Android 14+ / API 34+）。
  ///
  /// 用药提醒使用 fullScreenIntent=true；Android 14 起该能力默认只对闹钟类
  /// 应用自动授予，其余应用需用户在设置页手动开启，否则通知会被静默降级为
  /// 横幅（仍有声音+振动，但锁屏不再全屏亮起）。
  /// Android 13 及以下该方法直接返回 true，不会弹任何界面。
  Future<void> _requestFullScreenIntentPermission() async {
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return;
    try {
      final granted = await androidPlugin.requestFullScreenIntentPermission();
      debugPrint('✅ [TP-Debug] requestFullScreenIntentPermission 结果: $granted');
    } catch (e) {
      debugPrint('⚠️ [TP-Debug] requestFullScreenIntentPermission 异常(非致命): $e');
    }
  }

  Future<bool> hasPermission() async {
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return true;
    return await androidPlugin.areNotificationsEnabled() ?? false;
  }

  // ==================== ID 生成 ====================

  /// 计算确定性通知 ID（供调度与取消及单元测试使用）
  int _safeNotifyId(String drugId, {int offset = 0}) {
    return (drugId.hashCode.abs() % 2147483646) + offset + 1;
  }

  @visibleForTesting
  int computeNotificationId(String drugId, {int offset = 0}) =>
      _safeNotifyId(drugId, offset: offset);

  @visibleForTesting
  int get activeFallbackTimerCount => _fallbackTimers.length;

  @visibleForTesting
  void registerFallbackTimerForTest({
    required int id,
    required Duration delay,
    required String title,
    required String body,
    required String drugId,
  }) {
    _scheduleTimerFallback(
      id: id,
      delay: delay,
      title: title,
      body: body,
      drugId: drugId,
    );
  }

  @visibleForTesting
  void cancelTimerByIdForTest(int id) {
    _cancelFallbackTimer(id);
  }

  @visibleForTesting
  List<DateTime> computeDiscreteSlotsForTest(Drug drug, DateTime now) =>
      _computeUpcomingDiscreteSlots(drug, now);

  // ==================== 通知模板 ====================

  AndroidNotificationDetails _buildAndroidDetails({
    required String channelId,
    required String channelName,
    String channelDesc = '',
    bool highImportance = true,
  }) {
    return AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDesc,
      importance: highImportance ? Importance.max : Importance.high,
      priority: highImportance ? Priority.max : Priority.high,
      enableVibration: true,
      playSound: true,
      showWhen: true,
      category: AndroidNotificationCategory.alarm,
      audioAttributesUsage: AudioAttributesUsage.alarm,
      visibility: NotificationVisibility.public,
      autoCancel: true,
      fullScreenIntent: highImportance,
      usesChronometer: highImportance,
      actions: <AndroidNotificationAction>[
        const AndroidNotificationAction(
          'take_dose',
          '已服药',
          showsUserInterface: true,
          cancelNotification: true,
        ),
        const AndroidNotificationAction(
          'snooze_5min',
          '5分钟后提醒',
          showsUserInterface: true,
          cancelNotification: true,
        ),
      ],
    );
  }

  NotificationDetails _buildDetails({
    required String channelId,
    required String channelName,
    String channelDesc = '',
    bool highImportance = true,
  }) {
    return NotificationDetails(
      android: _buildAndroidDetails(
        channelId: channelId,
        channelName: channelName,
        channelDesc: channelDesc,
        highImportance: highImportance,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );
  }

  // ==================== 调度引擎 ====================

  Future<void> scheduleMedicineReminder(Drug drug,
      {String? recommendedSite}) async {
    debugPrint('🔍 [TP-Debug] ==== scheduleMedicineReminder 开始 ====');
    debugPrint('🔍 [TP-Debug] 药物: ${drug.name}, ID: ${drug.id}');
    debugPrint('🔍 [TP-Debug] 推荐部位: $recommendedSite');
    debugPrint('🔍 [TP-Debug] 模式: ${drug.isDiscreteMode ? "日内离散" : "固定间隔"}');
    debugPrint('🔍 [TP-Debug] reminderEnabled: ${drug.reminderEnabled}');
    debugPrint('🔍 [TP-Debug] nextDoseTime: ${drug.nextDoseTime}');
    debugPrint('🔍 [TP-Debug] dailyReminderTimes: ${drug.dailyReminderTimes}');
    debugPrint(
        '🔍 [TP-Debug] interval: ${drug.intervalValue} ${drug.intervalUnit.name}');

    // 先清理该药物旧的 0..7 槽位与本地兜底 Timer，避免重排后残留重复通知
    for (int i = 0; i < 8; i++) {
      final slotId = _safeNotifyId(drug.id, offset: i);
      _cancelFallbackTimer(slotId);
      try {
        await _plugin.cancel(slotId);
      } catch (_) {}
    }

    if (!drug.reminderEnabled) {
      _cancelFallbackTimer(_safeNotifyId(drug.id, offset: 99));
      try {
        await _plugin.cancel(_safeNotifyId(drug.id, offset: 99));
      } catch (_) {}
      debugPrint('⚠️ [TP-Debug] 提醒未启用，已清空');
      return;
    }

    final now = DateTime.now();
    if (drug.nextDoseTime != null && drug.nextDoseTime!.isAfter(now)) {
      debugPrint('🔍 [TP-Debug] 调度主槽位 nextDoseTime=${drug.nextDoseTime}');
      await _scheduleOneShotAt(
        drug: drug,
        doseTime: drug.nextDoseTime!,
        offset: 0,
        recommendedSite: recommendedSite,
      );
    } else {
      debugPrint('⚠️ [TP-Debug] nextDoseTime 为空或已过期，跳过主槽位');
    }

    // 日内离散模式：预排未来 24 小时内的其余时间点（最多 7 个追加槽位，共 <= 8）
    if (drug.isDiscreteMode && drug.dailyReminderTimes.isNotEmpty) {
      final extraSlots = _computeUpcomingDiscreteSlots(drug, now);
      var offset = 1;
      for (final slotTime in extraSlots) {
        if (offset >= 8) break;
        await _scheduleOneShotAt(
          drug: drug,
          doseTime: slotTime,
          offset: offset,
          recommendedSite: recommendedSite,
        );
        offset++;
      }
    }

    debugPrint('✅ [TP-Debug] ==== scheduleMedicineReminder 完成 ====');
  }

  /// 计算未来 24 小时内（不含已在主槽位排程的 `nextDoseTime`）的日内离散提醒时间列表。
  List<DateTime> _computeUpcomingDiscreteSlots(Drug drug, DateTime now) {
    if (!drug.isDiscreteMode || drug.dailyReminderTimes.isEmpty) {
      return const [];
    }
    final horizon = now.add(const Duration(hours: 24));
    final candidates = <DateTime>[];
    for (int dayDelta = 0; dayDelta <= 1; dayDelta++) {
      final day = DateTime(now.year, now.month, now.day + dayDelta);
      for (final hhmm in drug.dailyReminderTimes) {
        final parts = hhmm.split(':');
        if (parts.length != 2) continue;
        final hour = int.tryParse(parts[0]);
        final minute = int.tryParse(parts[1]);
        if (hour == null ||
            minute == null ||
            hour < 0 ||
            hour > 23 ||
            minute < 0 ||
            minute > 59) {
          continue;
        }
        final dt = DateTime(day.year, day.month, day.day, hour, minute);
        if (!dt.isAfter(now) || dt.isAfter(horizon)) continue;
        if (drug.nextDoseTime != null &&
            dt.difference(drug.nextDoseTime!).abs() <
                const Duration(seconds: 60)) {
          continue;
        }
        candidates.add(dt);
      }
    }
    candidates.sort();
    return candidates.take(7).toList();
  }

  /// 构建通知正文（含推荐注射部位）
  String _buildNotificationBody(String drugName, {String? recommendedSite}) {
    if (recommendedSite != null && recommendedSite.isNotEmpty) {
      return '伙伴，该使用 $drugName 了。建议注射部位: $recommendedSite';
    }
    return '伙伴，该使用 $drugName 了。';
  }

  /// 三级降级调度器：alarmClock → exactAllowWhileIdle → inexactAllowWhileIdle
  Future<void> _zonedScheduleWithFallback({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails details,
    String? payload,
  }) async {
    const modes = [
      AndroidScheduleMode.alarmClock,
      AndroidScheduleMode.exactAllowWhileIdle,
      AndroidScheduleMode.inexactAllowWhileIdle,
    ];
    for (var i = 0; i < modes.length; i++) {
      final mode = modes[i];
      try {
        await _plugin.zonedSchedule(
          id,
          title,
          body,
          scheduledDate,
          details,
          androidScheduleMode: mode,
          payload: payload,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
        debugPrint('✅ [TP-Debug] zonedSchedule(${mode.name}) 已挂载 id=$id');
        return;
      } on PlatformException catch (e) {
        debugPrint('⚠️ [TP-Debug] ${mode.name} PlatformException: $e');
      } catch (e) {
        debugPrint('⚠️ [TP-Debug] ${mode.name} 失败: $e');
      }
    }
    debugPrint('❌ [TP-Debug] 三级 zonedSchedule 均失败 id=$id');
  }

  /// 针对一个绝对时间注册一次性提醒（同时注册 Timer 兜底）
  Future<void> _scheduleOneShotAt({
    required Drug drug,
    required DateTime doseTime,
    int offset = 0,
    String? recommendedSite,
  }) async {
    final utcNow = DateTime.now().toUtc();
    final utcDose = doseTime.toUtc();
    final diff = utcDose.difference(utcNow);

    final body =
        _buildNotificationBody(drug.name, recommendedSite: recommendedSite);

    debugPrint('⏰ [TP-Debug] 时间差: ${diff.inSeconds} 秒 (offset=$offset)');

    tz.TZDateTime scheduledDate;
    if (diff <= Duration.zero) {
      debugPrint('❌ [TP-Debug] 时间已过去！保底 10 秒');
      scheduledDate =
          tz.TZDateTime.from(utcNow.add(const Duration(seconds: 10)), tz.UTC);
    } else {
      scheduledDate = tz.TZDateTime.from(utcDose, tz.UTC);
    }

    final safeId = _safeNotifyId(drug.id, offset: offset);
    final diffSeconds =
        scheduledDate.difference(tz.TZDateTime.now(tz.UTC)).inSeconds;

    debugPrint('🚀 [TP-Debug] 距离触发 $diffSeconds 秒, ID=$safeId');

    final details = _buildDetails(
      channelId: reminderChannelId,
      channelName: reminderChannelName,
      channelDesc: reminderChannelDesc,
    );

    await _zonedScheduleWithFallback(
      id: safeId,
      title: '💊 用药时间到',
      body: body,
      scheduledDate: scheduledDate,
      details: details,
      payload: drug.id,
    );

    // Timer 前台兜底
    _scheduleTimerFallback(
      id: safeId,
      delay: Duration(seconds: diffSeconds),
      title: '💊 用药时间到',
      body: body,
      drugId: drug.id,
    );

    debugPrint('✅ [TP-Debug] _scheduleOneShotAt 完成 (id=$safeId)');
  }

  // ───────────────── Snooze ─────────────────

  Future<void> scheduleSnoozeReminder(String drugId, String drugName) async {
    debugPrint('⏰ [TP-Debug] scheduleSnoozeReminder: drugId=$drugId');

    final snoozeId = _safeNotifyId(drugId, offset: 99);
    const delay = Duration(minutes: 5);
    final target = DateTime.now().add(delay);

    debugPrint('⏰ [TP-Debug] Snooze ID: $snoozeId, 延迟: ${delay.inSeconds}秒');

    // Timer 兜底
    _scheduleTimerFallback(
      id: snoozeId,
      delay: delay,
      title: '💊 5分钟到了',
      body: '伙伴，该使用 $drugName 了。',
      drugId: drugId,
    );

    // zonedSchedule 系统级（含三级降级）
    final details = _buildDetails(
      channelId: reminderChannelId,
      channelName: reminderChannelName,
      channelDesc: reminderChannelDesc,
    );
    await _zonedScheduleWithFallback(
      id: snoozeId,
      title: '💊 5分钟到了',
      body: '伙伴，该使用 $drugName 了。',
      scheduledDate: tz.TZDateTime.from(target.toUtc(), tz.UTC),
      details: details,
      payload: drugId,
    );

    debugPrint('⏰ [TP-Debug] scheduleSnoozeReminder 完成');
  }

  // ───────────────── Timer 兜底 ─────────────────

  void _cancelFallbackTimer(int id) {
    final existing = _fallbackTimers.remove(id);
    existing?.cancel();
  }

  void _cancelAllFallbackTimers() {
    for (final timer in _fallbackTimers.values) {
      timer.cancel();
    }
    _fallbackTimers.clear();
  }

  Timer? _scheduleTimerFallback({
    required int id,
    required Duration delay,
    required String title,
    required String body,
    required String drugId,
  }) {
    _cancelFallbackTimer(id);
    if (delay <= Duration.zero || delay > const Duration(days: 1)) {
      debugPrint('⏱ [TP-Debug] Timer 兜底跳过: delay=${delay.inSeconds}s');
      return null;
    }
    debugPrint('⏱ [TP-Debug] Timer 兜底注册: id=$id, ${delay.inSeconds}秒后');
    final timer = Timer(delay, () async {
      _fallbackTimers.remove(id);
      debugPrint('⏱ [TP-Debug] >>> Timer 兜底触发！id=$id <<<');
      try {
        final details = _buildDetails(
          channelId: reminderChannelId,
          channelName: reminderChannelName,
          channelDesc: reminderChannelDesc,
        );
        await _plugin.show(id, title, body, details, payload: drugId);
        debugPrint('✅ [TP-Debug] >>> Timer 兜底通知已弹出！id=$id <<<');
      } catch (e) {
        debugPrint('💥 [TP-Debug] Timer 兜底通知失败: $e');
      }
    });
    _fallbackTimers[id] = timer;
    return timer;
  }

  // ==================== 即时通知测试 ====================

  Future<void> showImmediately() async {
    debugPrint('🔍 [TP-Debug] --- showImmediately ---');
    final details = _buildDetails(
      channelId: testChannelId,
      channelName: testChannelName,
      channelDesc: testChannelDesc,
    );
    await _plugin.show(8888, '🧪 即时测试', '基础通知通道正常！', details,
        payload: 'immediate_test');
    debugPrint('✅ [TP-Debug] show() 已调用');
  }

  Future<void> testFiveSecondsNotification() async {
    debugPrint('🔍 [TP-Debug] --- testFiveSecondsNotification 开始 ---');
    const testDelay = Duration(seconds: 5);
    const testId = 9999;

    final details = _buildDetails(
      channelId: testChannelId,
      channelName: testChannelName,
      channelDesc: testChannelDesc,
    );

    final now = tz.TZDateTime.now(tz.local);
    await _zonedScheduleWithFallback(
      id: testId,
      title: '🧪 存活性测试',
      body: '如果这条通知在5秒后出现，说明定时通知通道工作正常！',
      scheduledDate: now.add(testDelay),
      details: details,
    );

    _scheduleTimerFallback(
      id: testId,
      delay: testDelay,
      title: '🧪 存活性测试',
      body: 'Dart Timer 兜底触发的测试通知。',
      drugId: 'alarm_test',
    );
    debugPrint('✅ [TP-Debug] --- testFiveSecondsNotification 完成 ---');
  }

  Future<void> cancelTestNotification() async {
    _cancelFallbackTimer(9999);
    await _plugin.cancel(9999);
  }

  // ==================== 取消操作 ====================

  Future<void> cancelDrugReminders(String drugId) async {
    debugPrint('🔍 [TP-Debug] cancelDrugReminders 开始, drugId: $drugId');
    final baseId = _safeNotifyId(drugId);
    _cancelFallbackTimer(baseId);
    await _plugin.cancel(baseId);
    for (int i = 0; i < 10; i++) {
      final slotId = _safeNotifyId(drugId, offset: i);
      _cancelFallbackTimer(slotId);
      await _plugin.cancel(slotId);
    }
    final snoozeId = _safeNotifyId(drugId, offset: 99);
    _cancelFallbackTimer(snoozeId);
    await _plugin.cancel(snoozeId);
    debugPrint('✅ [TP-Debug] cancelDrugReminders 完成');
  }

  Future<void> cancelAll() async {
    debugPrint('🔍 [TP-Debug] cancelAll()');
    _cancelAllFallbackTimers();
    await _plugin.cancelAll();
  }

  Future<List<PendingNotificationRequest>> pendingNotifications() async {
    final pending = await _plugin.pendingNotificationRequests();
    debugPrint('🔍 [TP-Debug] 待处理通知数量: ${pending.length}');
    return pending;
  }

  // ==================== 启动自愈 ====================

  /// 启动自愈：把「应该存在但系统里已经丢失」的用药提醒重新挂上。
  ///
  /// 背景：部分 OEM（HyperOS / MIUI 等）在应用进程被清理、被强行停止或
  /// 省电策略介入时会移除 AlarmManager 中的闹钟，且不会回调通知 App，
  /// 只能在每次启动时做一次对账。
  ///
  /// 判定方式：对每个启用了提醒且 nextDoseTime 仍在未来的药物，检查插件
  /// 待处理列表里是否还有它的通知 ID；缺失则重新调度。zonedSchedule 为
  /// 同 ID 覆盖写，因此重复调用是幂等的。
  ///
  /// 返回本次补挂的提醒条数。
  Future<int> restoreMissingSchedules(List<Drug> drugs) async {
    if (drugs.isEmpty) return 0;

    List<int> pendingIds;
    try {
      final pending = await _plugin.pendingNotificationRequests();
      pendingIds = pending.map((e) => e.id).toList();
    } catch (e) {
      debugPrint('⚠️ [TP-Debug] 读取待处理通知失败，跳过启动自愈: $e');
      return 0;
    }

    final now = DateTime.now();
    var restored = 0;
    for (final drug in drugs) {
      if (!drug.reminderEnabled) continue;
      final next = drug.nextDoseTime;
      if (next == null || !next.isAfter(now)) continue;

      final id = _safeNotifyId(drug.id);
      if (pendingIds.contains(id)) continue;

      debugPrint('🔧 [TP-Debug] 启动自愈：补挂 ${drug.name} 的提醒 (id=$id)');
      await scheduleMedicineReminder(drug);
      restored++;
    }

    if (restored > 0) {
      debugPrint('🔧 [TP-Debug] 启动自愈完成，共补挂 $restored 条提醒');
    } else {
      debugPrint('🔧 [TP-Debug] 启动自愈：无需补挂');
    }
    return restored;
  }
}
