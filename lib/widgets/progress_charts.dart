import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../models/daily_record.dart';
import '../services/metrics_engine.dart';
import '../theme/app_theme.dart';

/// Actual vs target bar chart that never invents values for untracked days (S02.4).
class ActualVsTargetChart extends StatelessWidget {
  const ActualVsTargetChart({
    super.key,
    required this.summaries,
    this.showMg = false,
  });

  final List<DaySummary> summaries;
  final bool showMg;

  @override
  Widget build(BuildContext context) {
    if (summaries.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            'Log your first day to see actual vs target trends.',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
        ),
      );
    }

    final values = summaries.map((s) {
      final actual = showMg ? s.labeledMg : s.pouchCount.toDouble();
      final target = showMg
          ? (s.targetMg ?? 0.0)
          : (s.targetPouches?.toDouble() ?? 0.0);
      return max(actual, target);
    });
    final maxVal = max(1.0, values.fold<double>(0.0, max));

    return SizedBox(
      height: 165,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final s in summaries)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: _DayBar(summary: s, maxVal: maxVal, showMg: showMg),
              ),
            ),
        ],
      ),
    );
  }
}

class _DayBar extends StatelessWidget {
  const _DayBar({
    required this.summary,
    required this.maxVal,
    required this.showMg,
  });

  final DaySummary summary;
  final double maxVal;
  final bool showMg;

  @override
  Widget build(BuildContext context) {
    final isUntracked =
        summary.status == DayTrackingStatus.untracked &&
        summary.pouchCount == 0;
    final actual = showMg ? summary.labeledMg : summary.pouchCount.toDouble();
    final target = showMg
        ? summary.targetMg
        : summary.targetPouches?.toDouble();

    final barColor = isUntracked
        ? AppTheme.border
        : summary.isConfirmedZero
        ? AppTheme.mint
        : summary.isOverTarget
        ? AppTheme.coral
        : AppTheme.sky;

    final heightFraction = isUntracked
        ? 0.06
        : (actual / maxVal).clamp(0.08, 1.0);
    final targetFraction = target != null
        ? (target / maxVal).clamp(0.0, 1.0)
        : null;
    final dayLabel = summary.dateKey.length >= 10
        ? summary.dateKey.substring(8, 10)
        : summary.dateKey;

    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxH = constraints.maxHeight;
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 32),
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      Container(
                        width: double.infinity,
                        height: maxH * heightFraction,
                        decoration: BoxDecoration(
                          color: barColor.withValues(
                            alpha: isUntracked ? 0.35 : 0.85,
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      if (targetFraction != null)
                        Positioned(
                          bottom: (maxH * targetFraction).clamp(0.0, maxH - 2),
                          left: 0,
                          right: 0,
                          child: Container(height: 2, color: AppTheme.amber),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 6),
        Text(
          dayLabel,
          style: const TextStyle(fontSize: 10, color: AppTheme.textSecondary),
        ),
      ],
    );
  }
}

/// Calendar grid clearly differentiating untracked, partial, confirmed zero,
/// within-target, and over-target days (S02.4).
class TrackingStatusCalendar extends StatelessWidget {
  const TrackingStatusCalendar({
    super.key,
    required this.summaries,
    required this.selectedDateKey,
    required this.onSelectDate,
  });

  final List<DaySummary> summaries;
  final String? selectedDateKey;
  final ValueChanged<String> onSelectDate;

  @override
  Widget build(BuildContext context) {
    final recent = summaries.length > 28
        ? summaries.sublist(summaries.length - 28)
        : summaries;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final s in recent) _buildCell(s)],
        ),
        const SizedBox(height: 12),
        const Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            _LegendDot(color: AppTheme.mint, label: 'Confirmed zero'),
            _LegendDot(color: AppTheme.sky, label: 'Within target'),
            _LegendDot(color: AppTheme.coral, label: 'Over target'),
            _LegendDot(color: AppTheme.amber, label: 'Partial'),
            _LegendDot(color: AppTheme.border, label: 'Untracked'),
          ],
        ),
      ],
    );
  }

  Widget _buildCell(DaySummary s) {
    final isSelected = s.dateKey == selectedDateKey;
    Color fill;
    if (s.isConfirmedZero) {
      fill = AppTheme.mint;
    } else if (s.isOverTarget) {
      fill = AppTheme.coral;
    } else if (s.status == DayTrackingStatus.complete) {
      fill = AppTheme.sky;
    } else if (s.status == DayTrackingStatus.partial) {
      fill = AppTheme.amber;
    } else {
      fill = AppTheme.border;
    }

    final dayNum = s.dateKey.length >= 10
        ? s.dateKey.substring(8, 10)
        : s.dateKey;

    return InkWell(
      onTap: () => onSelectDate(s.dateKey),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? Colors.white : fill,
            width: isSelected ? 2 : 1.2,
          ),
        ),
        child: Text(
          dayNum,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: fill == AppTheme.border
                ? AppTheme.textSecondary
                : AppTheme.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
        ),
      ],
    );
  }
}
