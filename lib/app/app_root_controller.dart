import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/inventory_dashboard_screen.dart';
import '../screens/main_dashboard.dart';
import '../screens/onboarding/onboarding_wizard.dart';
import '../services/medication_service.dart';
import '../services/meds_widget_service.dart';
import '../services/notification_service.dart';
import '../services/resource_service.dart';
import '../services/theme_service.dart';
import '../services/tracker_update_service.dart';
import '../services/wiki_sync_service.dart';
import '../storage/disclaimer_repository.dart';
import '../storage/gender_identity_repository.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/record_dose_dialog.dart';

/// 全局 Navigator key —— 供桌面小组件动作从任意位置发起页面跳转。
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

/// 桌面小组件动作 → 主界面 Tab 切换的轻量广播通道。
final ValueNotifier<int?> widgetTabRequest = ValueNotifier<int?>(null);

const MethodChannel _widgetChannel =
    MethodChannel('com.daanser.transprism/widget_action');

class AppRootController extends StatefulWidget {
  final ThemeService themeService;

  const AppRootController({super.key, required this.themeService});

  @override
  State<AppRootController> createState() => _AppRootControllerState();
}

class _AppRootControllerState extends State<AppRootController>
    with WidgetsBindingObserver {
  final GenderIdentityRepository _genderRepository = GenderIdentityRepository();
  final DisclaimerRepository _disclaimerRepository = DisclaimerRepository();
  String? _genderIdentity;
  bool _onboardingCompleted = false;
  bool _isLoading = true;

  String _greetingName = '伙伴';
  String _namePrefix = '';

  static const _prefsGreetingName = 'user_greeting_name';
  static const _prefsNamePrefix = 'user_name_prefix';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadInitialPrefs();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      WikiSyncService.instance.syncAllInBackground();
      unawaited(TrackerUpdateService.instance.checkAndUpdate());
      unawaited(_initNotifications());
      unawaited(_initResourceService());
      unawaited(_initWidgetActions());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      MedsWidgetService.refresh();
      unawaited(_restoreMissingReminders());
    } else if (state == AppLifecycleState.paused) {
      MedsWidgetService.refresh();
    }
  }

  Future<void> _initNotifications() async {
    await NotificationService().initialize();
    await _restoreMissingReminders();
  }

  Future<void> _restoreMissingReminders() async {
    try {
      final drugs = await MedicationService.loadAllDrugs();
      await NotificationService().restoreMissingSchedules(drugs);
    } catch (e) {
      debugPrint('⚠️ [TP-Debug] 启动自愈失败(非致命): $e');
    }
  }

  Future<void> _initWidgetActions() async {
    _widgetChannel.setMethodCallHandler((call) async {
      if (call.method == 'onWidgetAction' && call.arguments is Map) {
        await _dispatchWidgetAction(
          Map<String, dynamic>.from(call.arguments as Map),
        );
      }
      return null;
    });

    try {
      final launch =
          await _widgetChannel.invokeMethod<dynamic>('getLaunchAction');
      if (launch is Map) {
        await _dispatchWidgetAction(Map<String, dynamic>.from(launch));
      }
    } catch (e) {
      debugPrint('⚠️ [TP-Widget] 拉取启动动作失败(非致命): $e');
    }

    await MedsWidgetService.refresh();
  }

  Future<void> _dispatchWidgetAction(Map<String, dynamic> args) async {
    final action = args['action'] as String?;
    final drugId = args['drugId'] as String?;
    final drugName = args['drugName'] as String?;
    debugPrint('🧩 [TP-Widget] action=$action drugId=$drugId name=$drugName');

    switch (action) {
      case 'open_record_sheet':
      case 'record_dose':
        await _openRecordSheetFromWidget(drugId, drugName);
        break;
      case 'stock_alert':
        await _openInventoryFromWidget();
        break;
      case 'open_meds':
        widgetTabRequest.value = 0;
        break;
      default:
        break;
    }
  }

  Future<void> _openRecordSheetFromWidget(
    String? drugId,
    String? drugName,
  ) async {
    if (drugId == null || drugId.isEmpty) {
      widgetTabRequest.value = 0;
      return;
    }

    await _awaitNavigatorReady();

    final context = appNavigatorKey.currentContext;
    if (context == null) {
      debugPrint('⚠️ [TP-Widget] Navigator 未就绪，无法拉起记录用药 Sheet');
      widgetTabRequest.value = 0;
      return;
    }

    final drugs = await MedicationService.loadAllDrugs();
    final matched = drugs.where((d) => d.id == drugId).toList();
    if (matched.isEmpty) {
      debugPrint('⚠️ [TP-Widget] 未找到药物 drugId=$drugId (${drugName ?? ''})');
      widgetTabRequest.value = 0;
      return;
    }

    if (!context.mounted) return;
    final recorded = await RecordDoseDialog.show(context, drug: matched.first);

    if (recorded != true) {
      debugPrint('🧩 [TP-Widget] 记录用药 Sheet 已取消，未写入任何数据');
      return;
    }

    await MedsWidgetService.refresh();
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(content: Text('已记录一次用药')),
    );
  }

  Future<void> _awaitNavigatorReady() async {
    for (var i = 0; i < 40; i++) {
      if (appNavigatorKey.currentState != null) {
        await WidgetsBinding.instance.endOfFrame;
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }

  Future<void> _openInventoryFromWidget() async {
    final nav = appNavigatorKey.currentState;
    if (nav == null) {
      widgetTabRequest.value = 0;
      return;
    }
    nav.push(
      MaterialPageRoute(builder: (_) => const InventoryDashboardScreen()),
    );
  }

  Future<void> _initResourceService() async {
    await ResourceService().initialize();
  }

  Future<void> _loadInitialPrefs() async {
    final prefsFuture = SharedPreferences.getInstance();
    final acceptedFuture = _disclaimerRepository.hasAccepted();
    final savedFuture = _genderRepository.getIdentity();
    final prefs = await prefsFuture;
    final accepted = await acceptedFuture;
    final saved = await savedFuture;

    final migrated = accepted && saved != null;
    final stored = prefs.getBool('onboarding_completed') ?? false;
    final completed = stored || migrated;
    if (migrated && !stored) {
      await prefs.setBool('onboarding_completed', true);
    }

    final name = prefs.getString(_prefsGreetingName);
    final prefix = prefs.getString(_prefsNamePrefix);

    if (!mounted) return;
    setState(() {
      _genderIdentity = saved;
      _onboardingCompleted = completed;
      _isLoading = false;
      if (name != null && name.isNotEmpty) _greetingName = name;
      if (prefix != null) _namePrefix = prefix;
    });
  }

  Future<void> _onOnboardingCompleted() async {
    await _loadInitialPrefs();
  }

  Future<void> _saveGreetingName(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsGreetingName, name);
    if (!mounted) return;
    setState(() => _greetingName = name);
  }

  Future<void> _saveNamePrefix(String prefix) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsNamePrefix, prefix);
    if (!mounted) return;
    setState(() => _namePrefix = prefix);
  }

  Future<void> _handleIdentityChange(String identity) async {
    await _genderRepository.saveIdentity(identity);
    if (!mounted) return;
    setState(() => _genderIdentity = identity);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: LoadingIndicator());
    }

    if (!_onboardingCompleted) {
      return OnboardingWizard(
        themeService: widget.themeService,
        onCompleted: _onOnboardingCompleted,
      );
    }

    final displayName =
        _namePrefix.isEmpty ? _greetingName : '$_namePrefix. $_greetingName';

    return MainDashboard(
      genderIdentity: _genderIdentity!,
      onIdentityChanged: _handleIdentityChange,
      greetingDisplayName: displayName,
      greetingName: _greetingName,
      namePrefix: _namePrefix,
      onGreetingNameChanged: _saveGreetingName,
      onNamePrefixChanged: _saveNamePrefix,
      themeService: widget.themeService,
    );
  }
}
