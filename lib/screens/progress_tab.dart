import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/daily_record.dart';
import '../models/pouch_event.dart';
import '../motion/depouch_motion_contracts.dart';
import '../motion/depouch_motion_fallbacks.dart';
import '../motion/depouch_motion_view.dart';
import '../services/metrics_engine.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/progress_charts.dart';
import '../widgets/responsive_center.dart';

/// Progress tab: daily/weekly/monthly charts (actual vs target, count vs labeled mg),
/// status calendar, daily event history with retrospective add/edit/delete,
/// self-reported wellness ratings, and sourced educational milestones (S02.3, S02.4, S01.9).
class ProgressTab extends StatefulWidget {
  const ProgressTab({super.key, required this.controller});

  final AppController controller;

  @override
  State<ProgressTab> createState() => _ProgressTabState();
}

class _ProgressTabState extends State<ProgressTab> {
  int _windowDays = 7;
  bool _showMg = false;
  String? _selectedDateKey;

  void _showAddRetrospectiveDialog(BuildContext context, String dateKey) {
    final c = widget.controller;
    var selectedProduct = c.defaultProduct;
    final mgCtrl = TextEditingController(
      text:
          (selectedProduct?.mgPerPouch ?? c.profile?.baselineMgPerPouch ?? 6.0)
              .toString(),
    );
    final triggerCtrl = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: AppTheme.surface,
          title: Text('Add Entry for $dateKey'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (c.products.length > 1) ...[
                DropdownButtonFormField<String>(
                  initialValue: selectedProduct?.id ?? c.products.first.id,
                  decoration: const InputDecoration(labelText: 'Product'),
                  items: c.products
                      .map(
                        (p) => DropdownMenuItem(
                          value: p.id,
                          child: Text('${p.name} (${p.formattedMg})'),
                        ),
                      )
                      .toList(),
                  onChanged: (id) {
                    if (id == null) return;
                    final match = c.products
                        .where((p) => p.id == id)
                        .firstOrNull;
                    if (match != null) {
                      setLocal(() {
                        selectedProduct = match;
                        mgCtrl.text = match.mgPerPouch.toString();
                      });
                    }
                  },
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: mgCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Labeled nicotine (mg)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: triggerCtrl,
                decoration: const InputDecoration(
                  labelText: 'Context / trigger (optional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final mg = double.tryParse(mgCtrl.text.trim());
                final date = PouchEvent.parseDateKey(dateKey);
                final now = c.nowLocal;
                final localDt = dateKey == c.todayKey
                    ? now
                    : DateTime(date.year, date.month, date.day, 12, 0);
                await c.logQuickPouch(
                  productOverride: selectedProduct,
                  mgOverride: mg != null && mg > 0 ? mg : null,
                  occurredAtLocal: localDt,
                  triggerLabel: triggerCtrl.text.trim().isEmpty
                      ? null
                      : triggerCtrl.text.trim(),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Add Entry'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      mgCtrl.dispose();
      triggerCtrl.dispose();
    });
  }

  void _showWellnessDialog(BuildContext context, String dateKey) {
    final existing = widget.controller.dailyRecords[dateKey];
    var sleep = existing?.sleepRating ?? 3;
    var mood = existing?.moodRating ?? 3;
    var oral = existing?.oralComfortRating ?? 3;
    var focus = existing?.concentrationRating ?? 3;
    final currentStatus = existing?.status ?? DayTrackingStatus.complete;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: AppTheme.surface,
          title: Text('Self-Reported Check-In ($dateKey)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Sleep quality: $sleep / 5'),
                Slider(
                  value: sleep.toDouble(),
                  min: 1,
                  max: 5,
                  divisions: 4,
                  activeColor: AppTheme.mint,
                  onChanged: (v) => setLocal(() => sleep = v.round()),
                ),
                Text('Mood: $mood / 5'),
                Slider(
                  value: mood.toDouble(),
                  min: 1,
                  max: 5,
                  divisions: 4,
                  activeColor: AppTheme.mint,
                  onChanged: (v) => setLocal(() => mood = v.round()),
                ),
                Text('Oral comfort: $oral / 5'),
                Slider(
                  value: oral.toDouble(),
                  min: 1,
                  max: 5,
                  divisions: 4,
                  activeColor: AppTheme.mint,
                  onChanged: (v) => setLocal(() => oral = v.round()),
                ),
                Text('Concentration: $focus / 5'),
                Slider(
                  value: focus.toDouble(),
                  min: 1,
                  max: 5,
                  divisions: 4,
                  activeColor: AppTheme.mint,
                  onChanged: (v) => setLocal(() => focus = v.round()),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                await widget.controller.setDayStatus(
                  dateKey,
                  currentStatus,
                  sleepRating: sleep,
                  moodRating: mood,
                  oralComfortRating: oral,
                  concentrationRating: focus,
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final profile = c.profile;
    final snap = c.progressSnapshot;
    if (profile == null || snap == null) return const SizedBox.shrink();

    final summaries = c.daySummaries;
    final chartSummaries = summaries.length > _windowDays
        ? summaries.sublist(summaries.length - _windowDays)
        : summaries;
    final activeDateKey = _selectedDateKey ?? snap.todayKey;
    final dayEvents = c.events
        .where((e) => e.localDateKey == activeDateKey)
        .toList();
    final dayRecord = c.dailyRecords[activeDateKey];

    final reclaimedCount = c.habitContexts.where((h) => h.everReclaimed).length;
    final maturity = ((snap.trackedDaysCount * 0.04) + (reclaimedCount * 0.12))
        .clamp(0.0, 1.0);
    final coherence = (snap.withinTargetStreakDays / 14.0).clamp(0.0, 1.0);

    return ResponsiveCenter(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        children: [
          const Text(
            'Progress & History',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),

          // Freedom Identity (Monotonic Procedural Sculpture)
          SizedBox(
            height: 175,
            width: double.infinity,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: DepouchMotionView(
                assetId: DepouchMotionAsset.freedomIdentity.id,
                assetPath: DepouchMotionAsset.freedomIdentity.assetPath,
                artboardName: DepouchMotionAsset.freedomIdentity.artboardName,
                stateMachineName:
                    DepouchMotionAsset.freedomIdentity.stateMachineName,
                driveTicker: true,
                alwaysDraw: true,
                onBind: (vm, reduced) {
                  final w = MotionBindingWriter(vm);
                  w.setNumber(
                    'seed',
                    (profile.createdAtUtc.millisecondsSinceEpoch % 999998) +
                        1.0,
                  );
                  w.setNumber('maturity', maturity);
                  w.setNumber('coherence', coherence);
                  w.setNumber('reclaimedRoutines', reclaimedCount.toDouble());
                  w.setNumber(
                    'confirmedZeroDays',
                    snap.confirmedZeroDaysCount.toDouble(),
                  );
                  w.setEnum('strategyArchetype', profile.strategy.name);
                  w.setEnum('qualityTier', 'standard');
                  w.setBool('isPaused', false);
                  w.setBool('reducedMotion', reduced);
                  return w.missing;
                },
                fallbackBuilder: (_) => UnboundStageFallback(
                  title: 'Freedom Identity',
                  subtitle:
                      '${snap.trackedDaysCount} tracked ${snap.trackedDaysCount == 1 ? 'day' : 'days'} • $reclaimedCount reclaimed',
                  accent: AppTheme.cyan,
                  icon: Icons.blur_on_rounded,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Honest KPI Grid
          Row(
            children: [
              Expanded(
                child: _StatBox(
                  title: 'Confirmed Savings',
                  value:
                      '${profile.currencySymbol}${snap.confirmedEstimatedSavings.toStringAsFixed(2)}',
                  subtitle:
                      'From ${snap.trackedDaysCount} confirmed ${snap.trackedDaysCount == 1 ? 'day' : 'days'}',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatBox(
                  title: 'Actual Logged Spend',
                  value:
                      '${profile.currencySymbol}${snap.totalActualEstimatedSpend.toStringAsFixed(2)}',
                  subtitle: '${snap.confirmedPouchesAvoided} pouches avoided',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _StatBox(
                  title: 'Avg Interval',
                  value: snap.averageIntervalMinutes != null
                      ? '${snap.averageIntervalMinutes!.round()} min'
                      : '—',
                  subtitle: 'Between logged pouches',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatBox(
                  title: 'Untracked Days',
                  value: '${snap.untrackedDaysCount}',
                  subtitle: 'Excluded from savings/streaks',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Actual vs Target Chart
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Actual vs Target',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final d in [7, 14, 30])
                            ChoiceChip(
                              label: Text('${d}d'),
                              selected: _windowDays == d,
                              onSelected: (_) =>
                                  setState(() => _windowDays = d),
                            ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Pouch Count'),
                        selected: !_showMg,
                        onSelected: (_) => setState(() => _showMg = false),
                      ),
                      ChoiceChip(
                        label: const Text('Labeled mg'),
                        selected: _showMg,
                        onSelected: (_) => setState(() => _showMg = true),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ActualVsTargetChart(
                    summaries: chartSummaries,
                    showMg: _showMg,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Amber line = target. Gray bars = untracked days (never treated as zero use).',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Status Calendar
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Daily Tracking Calendar',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  TrackingStatusCalendar(
                    summaries: summaries,
                    selectedDateKey: activeDateKey,
                    onSelectDate: (k) => setState(() => _selectedDateKey = k),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Selected Day Event History & Retrospective Editing
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                'History • $activeDateKey',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () =>
                        _showWellnessDialog(context, activeDateKey),
                    child: const Text('Wellness'),
                  ),
                  TextButton(
                    onPressed: () =>
                        _showAddRetrospectiveDialog(context, activeDateKey),
                    child: const Text('+ Add'),
                  ),
                ],
              ),
            ],
          ),
          if (dayRecord != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Status: ${dayRecord.status.label}'
                '${dayRecord.oralComfortRating != null ? ' • Oral comfort ${dayRecord.oralComfortRating}/5' : ''}'
                '${dayRecord.sleepRating != null ? ' • Sleep ${dayRecord.sleepRating}/5' : ''}',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.textSecondary,
                ),
              ),
            ),
          if (dayEvents.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'No pouch events logged on this date.',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: () => c.setDayStatus(
                        activeDateKey,
                        DayTrackingStatus.confirmedZero,
                      ),
                      child: const Text('Confirm Zero-Use for This Date'),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final ev in dayEvents)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    title: Text(
                      '${ev.productNameSnapshot ?? 'Pouch'} • '
                      '${ev.quantity}x ${ev.mgPerPouch} mg'
                      '${ev.isLegacyAggregate ? ' (Legacy daily total)' : ''}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      'Est. ${profile.currencySymbol}${ev.estimatedCost.toStringAsFixed(2)}'
                      '${ev.triggerLabel != null ? ' • ${ev.triggerLabel}' : ''}',
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                    trailing: IconButton(
                      tooltip: 'Delete entry',
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppTheme.coral,
                      ),
                      onPressed: () => c.deletePouchEvent(ev.id),
                    ),
                  ),
                ),
              ),

          const SizedBox(height: 18),
          const Text(
            'Behavioral Milestones & Sourced Education',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Based on confirmed nicotine-free days. Educational summaries cite general cessation guidance and do not guarantee individual biological recovery timelines.',
            style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 10),
          for (final m in MetricsEngine.educationalMilestones)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  leading: SizedBox(
                    width: 40,
                    height: 40,
                    child: DepouchMotionView(
                      assetId: DepouchMotionAsset.milestoneRelease.id,
                      assetPath: DepouchMotionAsset.milestoneRelease.assetPath,
                      artboardName:
                          DepouchMotionAsset.milestoneRelease.artboardName,
                      stateMachineName:
                          DepouchMotionAsset.milestoneRelease.stateMachineName,
                      fit: Fit.contain,
                      onBind: (vm, reduced) {
                        final unlocked =
                            snap.confirmedZeroDaysCount >=
                            m.requiredConfirmedZeroDays;
                        final tier = m.requiredConfirmedZeroDays <= 1
                            ? 'day1'
                            : (m.requiredConfirmedZeroDays <= 3
                                  ? 'day3'
                                  : (m.requiredConfirmedZeroDays <= 7
                                        ? 'day7'
                                        : (m.requiredConfirmedZeroDays <= 14
                                              ? 'day14'
                                              : 'day30')));
                        final w = MotionBindingWriter(vm);
                        w.setEnum('milestoneTier', tier);
                        w.setBool('isUnlocked', unlocked);
                        w.setNumber(
                          'confirmedZeroDays',
                          snap.confirmedZeroDaysCount.toDouble(),
                        );
                        w.setBool('isPaused', false);
                        w.setBool('reducedMotion', reduced);
                        return w.missing;
                      },
                      fallbackBuilder: (_) => Icon(
                        snap.confirmedZeroDaysCount >=
                                m.requiredConfirmedZeroDays
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color:
                            snap.confirmedZeroDaysCount >=
                                m.requiredConfirmedZeroDays
                            ? AppTheme.mint
                            : AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  title: Text(
                    m.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${m.summary}\n${m.evidenceNote} (${m.sourceLabel})',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                      height: 1.35,
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: 'Open source',
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    onPressed: () => launchUrl(
                      Uri.parse(m.sourceUrl),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.title,
    required this.value,
    required this.subtitle,
  });

  final String title;
  final String value;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 11,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
