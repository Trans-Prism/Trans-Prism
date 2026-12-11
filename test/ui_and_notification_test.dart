import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trans_prism/models/drug_model.dart';
import 'package:trans_prism/screens/home_tab.dart';
import 'package:trans_prism/screens/inventory/drug_form_page.dart';
import 'package:trans_prism/screens/onboarding_screen.dart';
import 'package:trans_prism/services/notification_service.dart';
import 'package:trans_prism/theme/glass_theme.dart';
import 'package:trans_prism/theme/glass_tokens.dart';
import 'package:trans_prism/widgets/app_dialog.dart';
import 'package:trans_prism/widgets/app_pickers.dart';
import 'package:trans_prism/widgets/glass_dialog.dart';

Widget _wrapWithApp(Widget home) {
  return GlassTheme(
    tokens: GlassTokens.minimalLight,
    child: MaterialApp(home: home),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Custom AppDialog', () {
    testWidgets('AppDialog.confirm renders GlassDialog without AlertDialog',
        (tester) async {
      bool? dialogResult;

      await tester.pumpWidget(
        _wrapWithApp(
          Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  dialogResult = await AppDialog.confirm(
                    context,
                    title: '确认操作',
                    message: '这是一条自绘弹窗测试消息',
                    cancelText: '取消',
                    confirmText: '确认',
                  );
                },
                child: const Text('Open Confirm'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Confirm'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(GlassDialog), findsOneWidget);
      expect(find.text('确认操作'), findsOneWidget);

      await tester.tap(find.text('确认'));
      await tester.pumpAndSettle();
      expect(dialogResult, isTrue);
    });

    testWidgets('AppDialog.show returns custom action value', (tester) async {
      String? picked;

      await tester.pumpWidget(
        _wrapWithApp(
          Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  picked = await AppDialog.show<String>(
                    context,
                    title: '选择操作',
                    message: '请选择一个选项',
                    actions: const [
                      AppDialogAction<String>(label: 'A方案', value: 'A'),
                      AppDialogAction<String>(
                        label: 'B方案',
                        value: 'B',
                        isPrimary: true,
                      ),
                    ],
                  );
                },
                child: const Text('Open Show'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Show'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      await tester.tap(find.text('B方案'));
      await tester.pumpAndSettle();
      expect(picked, 'B');
    });
  });

  group('Custom AppDatePicker & AppTimePicker', () {
    testWidgets('AppDatePicker.show selects day and confirms', (tester) async {
      DateTime? selectedDate;

      await tester.pumpWidget(
        _wrapWithApp(
          Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  selectedDate = await AppDatePicker.show(
                    context,
                    initialDate: DateTime(2026, 6, 15),
                    firstDate: DateTime(2026, 1, 1),
                    lastDate: DateTime(2026, 12, 31),
                  );
                },
                child: const Text('Pick Date'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Pick Date'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('20').last);
      await tester.tap(find.text('20').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('确定'));
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();

      expect(selectedDate, DateTime(2026, 6, 20));
    });

    testWidgets('AppTimePicker.show confirms TimeOfDay', (tester) async {
      TimeOfDay? selectedTime;

      await tester.pumpWidget(
        _wrapWithApp(
          Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  selectedTime = await AppTimePicker.show(
                    context,
                    initialTime: const TimeOfDay(hour: 9, minute: 30),
                  );
                },
                child: const Text('Pick Time'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Pick Time'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('确定'));
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();

      expect(selectedTime, const TimeOfDay(hour: 9, minute: 30));
    });
  });

  group('Refactored Screens Smoke Tests', () {
    testWidgets('HomeTab renders core modules without exception',
        (tester) async {
      await tester.pumpWidget(
        _wrapWithApp(
          const Scaffold(
            body: HomeTab(
              genderIdentity: 'MtF',
              greetingDisplayName: '小光',
              moduleVisibility: {},
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('小光'), findsWidgets);
    });

    testWidgets('OnboardingScreen triggers onSelect callback', (tester) async {
      String? chosen;
      await tester.pumpWidget(
        _wrapWithApp(
          OnboardingScreen(onSelect: (id) => chosen = id),
        ),
      );
      await tester.pump();
      expect(find.text('欢迎来到跨性别工具箱'), findsOneWidget);

      await tester.tap(find.text('MtF (跨性别女性)'));
      await tester.pump();
      expect(chosen, isNotNull);
    });

    testWidgets('DrugFormPage renders form fields cleanly', (tester) async {
      await tester.pumpWidget(_wrapWithApp(const DrugFormPage()));
      await tester.pump();
      expect(find.byType(DrugFormPage), findsOneWidget);
      expect(find.byType(TextField), findsWidgets);
    });
  });

  group('NotificationService Logic & Timer Cleanup', () {
    test('computeNotificationId is deterministic and offset-unique', () {
      final svc = NotificationService();
      final id0 = svc.computeNotificationId('drug-estradiol-001');
      final id0Again = svc.computeNotificationId('drug-estradiol-001');
      final id1 = svc.computeNotificationId('drug-estradiol-001', offset: 1);
      final snoozeId =
          svc.computeNotificationId('drug-estradiol-001', offset: 99);

      expect(id0, greaterThan(0));
      expect(id0Again, equals(id0));
      expect(id1, isNot(equals(id0)));
      expect(snoozeId, isNot(equals(id0)));
    });

    test('computeDiscreteSlotsForTest excludes nextDoseTime and caps 24h window',
        () {
      final svc = NotificationService();
      final now = DateTime(2026, 6, 15, 7, 30);
      final drug = Drug(
        id: 'd1',
        name: '补佳乐',
        currentStock: 28,
        dosage: 1,
        intervalValue: 1,
        intervalUnit: IntervalUnit.days,
        dailyReminderTimes: ['08:00', '14:00', '20:00'],
        nextDoseTime: DateTime(2026, 6, 15, 8, 0),
      );

      final extra = svc.computeDiscreteSlotsForTest(drug, now);
      expect(
        extra,
        [
          DateTime(2026, 6, 15, 14, 0),
          DateTime(2026, 6, 15, 20, 0),
        ],
      );
    });

    test('fallback timers deduplicate by id and cancel cleanly', () {
      final svc = NotificationService();
      svc.cancelTimerByIdForTest(12345);
      final before = svc.activeFallbackTimerCount;

      svc.registerFallbackTimerForTest(
        id: 12345,
        delay: const Duration(minutes: 5),
        title: 't',
        body: 'b',
        drugId: 'd1',
      );
      expect(svc.activeFallbackTimerCount, before + 1);

      // Same ID re-registered should replace without increasing count
      svc.registerFallbackTimerForTest(
        id: 12345,
        delay: const Duration(minutes: 10),
        title: 't2',
        body: 'b2',
        drugId: 'd1',
      );
      expect(svc.activeFallbackTimerCount, before + 1);

      svc.cancelTimerByIdForTest(12345);
      expect(svc.activeFallbackTimerCount, before);
    });
  });
}
