import 'package:flutter/material.dart';

import 'glass_sheet.dart';

/// 自绘日期选择器 —— 替代系统 `showDatePicker`。
class AppDatePicker {
  AppDatePicker._();

  static Future<DateTime?> show(
    BuildContext context, {
    required DateTime initialDate,
    required DateTime firstDate,
    required DateTime lastDate,
  }) {
    return showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AppDatePickerSheet(
        initialDate: initialDate,
        firstDate: firstDate,
        lastDate: lastDate,
      ),
    );
  }
}

class _AppDatePickerSheet extends StatefulWidget {
  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;

  const _AppDatePickerSheet({
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
  });

  @override
  State<_AppDatePickerSheet> createState() => _AppDatePickerSheetState();
}

class _AppDatePickerSheetState extends State<_AppDatePickerSheet> {
  late DateTime _selected;
  late DateTime _viewMonth;

  static const _weekLabels = ['日', '一', '二', '三', '四', '五', '六'];

  @override
  void initState() {
    super.initState();
    _selected = DateTime(
      widget.initialDate.year,
      widget.initialDate.month,
      widget.initialDate.day,
    );
    _viewMonth = DateTime(_selected.year, _selected.month);
  }

  DateTime get _firstDay => DateTime(
        widget.firstDate.year,
        widget.firstDate.month,
        widget.firstDate.day,
      );

  DateTime get _lastDay => DateTime(
        widget.lastDate.year,
        widget.lastDate.month,
        widget.lastDate.day,
      );

  bool _isSelectable(DateTime day) =>
      !day.isBefore(_firstDay) && !day.isAfter(_lastDay);

  void _shiftMonth(int delta) {
    final next = DateTime(_viewMonth.year, _viewMonth.month + delta);
    final minMonth = DateTime(_firstDay.year, _firstDay.month);
    final maxMonth = DateTime(_lastDay.year, _lastDay.month);
    if (next.isBefore(minMonth) || next.isAfter(maxMonth)) return;
    setState(() => _viewMonth = next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textColor =
        isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333);
    final muted = isDark ? const Color(0xFF7A7A86) : const Color(0xFF9A9A96);
    final today = DateTime.now();

    final firstOfMonth = DateTime(_viewMonth.year, _viewMonth.month, 1);
    final daysInMonth =
        DateUtils.getDaysInMonth(_viewMonth.year, _viewMonth.month);
    final leadingBlanks = firstOfMonth.weekday % 7;

    final cells = <DateTime?>[
      for (int i = 0; i < leadingBlanks; i++) null,
      for (int d = 1; d <= daysInMonth; d++)
        DateTime(_viewMonth.year, _viewMonth.month, d),
    ];

    final canPrev = !_viewMonth.isAtSameMomentAs(
        DateTime(_firstDay.year, _firstDay.month));
    final canNext = !_viewMonth.isAtSameMomentAs(
        DateTime(_lastDay.year, _lastDay.month));

    return GlassSheet(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
          Row(
            children: [
              IconButton(
                onPressed: canPrev ? () => _shiftMonth(-1) : null,
                icon: Icon(
                  Icons.chevron_left_rounded,
                  color: canPrev ? textColor : muted.withValues(alpha: 0.3),
                ),
              ),
              Expanded(
                child: Text(
                  '${_viewMonth.year} 年 ${_viewMonth.month} 月',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
              ),
              IconButton(
                onPressed: canNext ? () => _shiftMonth(1) : null,
                icon: Icon(
                  Icons.chevron_right_rounded,
                  color: canNext ? textColor : muted.withValues(alpha: 0.3),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: _weekLabels
                .map(
                  (w) => Expanded(
                    child: Center(
                      child: Text(
                        w,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: muted,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cells.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio: 1.35,
            ),
            itemBuilder: (_, idx) {
              final day = cells[idx];
              if (day == null) return const SizedBox.shrink();
              final selectable = _isSelectable(day);
              final isSelected = DateUtils.isSameDay(day, _selected);
              final isToday = DateUtils.isSameDay(day, today);
              final selectedFg = primary.computeLuminance() > 0.55
                  ? const Color(0xFF3A1A22)
                  : Colors.white;

              return GestureDetector(
                onTap: selectable
                    ? () => setState(() => _selected = day)
                    : null,
                child: Container(
                  decoration: BoxDecoration(
                    color: isSelected
                        ? primary
                        : (isToday
                            ? primary.withValues(alpha: 0.12)
                            : Colors.transparent),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${day.day}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: isSelected || isToday
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isSelected
                          ? selectedFg
                          : (selectable
                              ? textColor
                              : muted.withValues(alpha: 0.35)),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 18),
          _PickerFooter(
            onCancel: () => Navigator.of(context).pop(),
            onConfirm: () => Navigator.of(context).pop(_selected),
          ),
        ],
          ),
        ),
      ),
    );
  }
}

/// 自绘双列滚轮时间选择器 —— 替代系统 `showTimePicker`。
class AppTimePicker {
  AppTimePicker._();

  static Future<TimeOfDay?> show(
    BuildContext context, {
    required TimeOfDay initialTime,
  }) {
    return showModalBottomSheet<TimeOfDay>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AppTimePickerSheet(initialTime: initialTime),
    );
  }
}

class _AppTimePickerSheet extends StatefulWidget {
  final TimeOfDay initialTime;

  const _AppTimePickerSheet({required this.initialTime});

  @override
  State<_AppTimePickerSheet> createState() => _AppTimePickerSheetState();
}

class _AppTimePickerSheetState extends State<_AppTimePickerSheet> {
  late int _hour;
  late int _minute;
  late final FixedExtentScrollController _hourCtrl;
  late final FixedExtentScrollController _minuteCtrl;

  @override
  void initState() {
    super.initState();
    _hour = widget.initialTime.hour;
    _minute = widget.initialTime.minute;
    _hourCtrl = FixedExtentScrollController(initialItem: _hour);
    _minuteCtrl = FixedExtentScrollController(initialItem: _minute);
  }

  @override
  void dispose() {
    _hourCtrl.dispose();
    _minuteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textColor =
        isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333);
    final muted = isDark ? const Color(0xFF7A7A86) : const Color(0xFF9A9A96);

    return GlassSheet(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
          Text(
            '选择时间',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 196,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  height: 44,
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 96,
                      child: ListWheelScrollView.useDelegate(
                        controller: _hourCtrl,
                        itemExtent: 44,
                        diameterRatio: 1.5,
                        physics: const FixedExtentScrollPhysics(),
                        onSelectedItemChanged: (v) =>
                            setState(() => _hour = v),
                        childDelegate: ListWheelChildBuilderDelegate(
                          childCount: 24,
                          builder: (_, idx) {
                            final selected = idx == _hour;
                            return Center(
                              child: Text(
                                idx.toString().padLeft(2, '0'),
                                style: TextStyle(
                                  fontSize: selected ? 22 : 17,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                  color: selected ? primary : muted,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    Text(
                      ':',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    SizedBox(
                      width: 96,
                      child: ListWheelScrollView.useDelegate(
                        controller: _minuteCtrl,
                        itemExtent: 44,
                        diameterRatio: 1.5,
                        physics: const FixedExtentScrollPhysics(),
                        onSelectedItemChanged: (v) =>
                            setState(() => _minute = v),
                        childDelegate: ListWheelChildBuilderDelegate(
                          childCount: 60,
                          builder: (_, idx) {
                            final selected = idx == _minute;
                            return Center(
                              child: Text(
                                idx.toString().padLeft(2, '0'),
                                style: TextStyle(
                                  fontSize: selected ? 22 : 17,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                  color: selected ? primary : muted,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _PickerFooter(
            onCancel: () => Navigator.of(context).pop(),
            onConfirm: () => Navigator.of(context)
                .pop(TimeOfDay(hour: _hour, minute: _minute)),
          ),
        ],
          ),
        ),
      ),
    );
  }
}

class _PickerFooter extends StatelessWidget {
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  const _PickerFooter({
    required this.onCancel,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final fg = primary.computeLuminance() > 0.55
        ? const Color(0xFF3A1A22)
        : Colors.white;

    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: onCancel,
            child: Container(
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : Colors.black.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                '取消',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: isDark
                      ? const Color(0xFFB4B4BE)
                      : const Color(0xFF6A6A66),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: GestureDetector(
            onTap: onConfirm,
            child: Container(
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: primary,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                '确定',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
