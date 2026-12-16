import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/daily_record.dart';
import '../models/habit_models.dart';
import '../models/product_profile.dart';
import '../motion/depouch_motion_contracts.dart';
import '../motion/depouch_motion_fallbacks.dart';
import '../motion/depouch_motion_view.dart';
import '../services/entitlement_service.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/responsive_center.dart';
import 'setback_sheet.dart';

/// Today tab: 1-tap default pouch logging, quick strength/product switching,
/// immediate undo, last-pouch timer, explicit day confirmation, prominent free SOS,
/// current Freedom Rehearsal, and compact honest progress (S02.2, S05.8, S07.3).
class TodayTab extends StatefulWidget {
  const TodayTab({
    super.key,
    required this.controller,
    required this.onOpenSos,
    required this.onOpenPaywall,
    required this.onOpenSettings,
    required this.onJumpToTab,
  });

  final AppController controller;
  final VoidCallback onOpenSos;
  final void Function(ProFeature? feature) onOpenPaywall;
  final VoidCallback onOpenSettings;
  final ValueChanged<int> onJumpToTab;

  @override
  State<TodayTab> createState() => _TodayTabState();
}

class _TodayTabState extends State<TodayTab> {
  int _logPulseSeq = 0;
  int _appliedLogPulseSeq = 0;
  int _undoPulseSeq = 0;
  int _appliedUndoPulseSeq = 0;
  int _confirmSealSeq = 0;
  int _appliedConfirmSealSeq = 0;
  int _rehearsalCompleteSeq = 0;
  int _appliedRehearsalCompleteSeq = 0;

  AppController get controller => widget.controller;
  VoidCallback get onOpenSos => widget.onOpenSos;
  void Function(ProFeature? feature) get onOpenPaywall => widget.onOpenPaywall;
  VoidCallback get onOpenSettings => widget.onOpenSettings;
  ValueChanged<int> get onJumpToTab => widget.onJumpToTab;

  String _formatDuration(Duration d) {
    final days = d.inDays;
    final hours = d.inHours % 24;
    final mins = d.inMinutes % 60;
    if (days > 0) return '${days}d ${hours}h';
    if (hours > 0) return '${hours}h ${mins}m';
    return '${mins}m';
  }

  Future<void> _logPouch(
    BuildContext context, {
    ProductProfile? product,
  }) async {
    HapticFeedback.lightImpact();
    final event = await controller.logQuickPouch(productOverride: product);
    if (!mounted || event == null) return;
    setState(() => _logPulseSeq++);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(
            'Logged ${event.productNameSnapshot ?? '${event.mgPerPouch} mg'} '
            '(${event.mgPerPouch == event.mgPerPouch.roundToDouble() ? event.mgPerPouch.toInt() : event.mgPerPouch} mg)',
          ),
        ),
      );
  }

  void _openSetbackSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SetbackSheet(
        contexts: controller.habitContexts,
        onSave: controller.saveSetbackReflection,
      ),
    );
  }

  void _showCompleteRehearsalDialog(
    BuildContext context,
    RehearsalItem rehearsal,
  ) {
    var outcome = NicotineOutcome.noUse;
    var intensity = 4;
    final notesCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: AppTheme.surface,
          title: const Text('Complete Rehearsal'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                rehearsal.title,
                style: const TextStyle(color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<NicotineOutcome>(
                initialValue: outcome,
                decoration: const InputDecoration(labelText: 'Outcome'),
                items: NicotineOutcome.values
                    .map(
                      (o) => DropdownMenuItem(value: o, child: Text(o.label)),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setLocal(() => outcome = v);
                },
              ),
              const SizedBox(height: 10),
              Text('Craving intensity: $intensity / 10'),
              Slider(
                value: intensity.toDouble(),
                min: 1,
                max: 10,
                divisions: 9,
                activeColor: AppTheme.mint,
                onChanged: (v) => setLocal(() => intensity = v.round()),
              ),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'What helped? (optional)',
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
                await controller.updateRehearsalStatus(
                  rehearsal: rehearsal,
                  status: RehearsalStatus.completed,
                  outcome: outcome,
                  cravingIntensity: intensity,
                  whatHelped: notesCtrl.text.trim().isEmpty
                      ? null
                      : notesCtrl.text.trim(),
                );
                if (mounted) {
                  setState(() => _rehearsalCompleteSeq++);
                }
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    ).whenComplete(notesCtrl.dispose);
  }

  @override
  Widget build(BuildContext context) {
    final profile = controller.profile;
    final snap = controller.progressSnapshot;
    if (profile == null || snap == null) return const SizedBox.shrink();

    final defaultProduct = controller.defaultProduct;
    final todayRecord = controller.dailyRecords[snap.todayKey];
    final todayStatus = todayRecord?.status ?? DayTrackingStatus.untracked;
    final target = snap.todayTargetPouches;
    final isOverTarget = target != null && snap.todayPouches > target;
    final rehearsal = controller.currentRehearsal;
    final proposals = controller.activeProposals;
    final radar = controller.cravingRadar;

    final progressNorm = target == null
        ? 0.28
        : (target == 0
              ? (snap.todayPouches > 0 ? 1.0 : 0.0)
              : (snap.todayPouches / target).clamp(0.0, 1.0));
    final overTargetRatio = (target != null && target > 0 && isOverTarget)
        ? ((snap.todayPouches - target) / target).clamp(0.0, 1.0)
        : (target == 0 && isOverTarget ? 1.0 : 0.0);
    final onPlanLabel = snap.timeOnPlan.inMinutes < 5
        ? 'Just started'
        : '${_formatDuration(snap.timeOnPlan)} on plan';

    return ResponsiveCenter(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        children: [
          // Header
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'DePouch',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    Text(
                      '$onPlanLabel • ${profile.strategy.label}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (controller.entitlements.isPro)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.mintDim,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'PRO',
                    style: TextStyle(
                      color: AppTheme.mint,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                )
              else
                TextButton(
                  onPressed: () => onOpenPaywall(null),
                  child: const Text(
                    'Pro',
                    style: TextStyle(
                      color: AppTheme.mint,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              IconButton(
                tooltip: 'Settings',
                onPressed: onOpenSettings,
                icon: const Icon(Icons.settings_outlined),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Primary Today Logging Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Text(
                        target == null
                            ? 'TODAY’S LOGGED USE'
                            : (isOverTarget
                                  ? 'OVER TODAY’S TARGET'
                                  : 'TODAY’S TARGET'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                          color: isOverTarget
                              ? AppTheme.coral
                              : AppTheme.textSecondary,
                        ),
                      ),
                      Text(
                        snap.timeSinceLastReportedPouch != null
                            ? 'Last pouch ${_formatDuration(snap.timeSinceLastReportedPouch!)} ago'
                            : 'Last pouch: none logged',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 84,
                        height: 84,
                        child: DepouchMotionView(
                          assetId: DepouchMotionAsset.dailyBudgetRing.id,
                          assetPath:
                              DepouchMotionAsset.dailyBudgetRing.assetPath,
                          artboardName:
                              DepouchMotionAsset.dailyBudgetRing.artboardName,
                          stateMachineName: DepouchMotionAsset
                              .dailyBudgetRing
                              .stateMachineName,
                          fit: Fit.contain,
                          onBind: (vm, reduced) {
                            final w = MotionBindingWriter(vm);
                            w.setNumber(
                              'usedCount',
                              snap.todayPouches.toDouble(),
                            );
                            w.setNumber(
                              'targetCount',
                              (target ?? 0).toDouble(),
                            );
                            w.setNumber('progressNorm', progressNorm);
                            w.setNumber('overTargetRatio', overTargetRatio);
                            w.setBool('isTrackingOnly', target == null);
                            w.setBool(
                              'isConfirmedDay',
                              todayStatus.isConfirmedTracked,
                            );
                            w.setBool('isPaused', false);
                            w.setBool('reducedMotion', reduced);
                            if (_logPulseSeq > _appliedLogPulseSeq) {
                              _appliedLogPulseSeq = _logPulseSeq;
                              w.fireTrigger('logPulse');
                            }
                            if (_undoPulseSeq > _appliedUndoPulseSeq) {
                              _appliedUndoPulseSeq = _undoPulseSeq;
                              w.fireTrigger('undoPulse');
                            }
                            if (_confirmSealSeq > _appliedConfirmSealSeq) {
                              _appliedConfirmSealSeq = _confirmSealSeq;
                              w.fireTrigger('confirmSeal');
                            }
                            return w.missing;
                          },
                          fallbackBuilder: (_) => DailyBudgetRingFallback(
                            progressNorm: progressNorm,
                            overTargetRatio: overTargetRatio,
                            isConfirmedDay: todayStatus.isConfirmedTracked,
                            isTrackingOnly: target == null,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.end,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  '${snap.todayPouches}',
                                  style: TextStyle(
                                    fontSize: 44,
                                    fontWeight: FontWeight.w800,
                                    color: isOverTarget
                                        ? AppTheme.coral
                                        : AppTheme.textPrimary,
                                  ),
                                ),
                                Flexible(
                                  child: Text(
                                    target != null
                                        ? ' / $target pouches'
                                        : ' pouches',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      color: AppTheme.textSecondary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${snap.todayLabeledMg.toStringAsFixed(snap.todayLabeledMg == snap.todayLabeledMg.roundToDouble() ? 0 : 1)} mg',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.mint,
                                  ),
                                ),
                                const Text(
                                  'labeled today',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (isOverTarget) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.coralDim,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Tough moment — your earlier progress still counts.',
                              style: TextStyle(fontSize: 12.5),
                            ),
                          ),
                          TextButton(
                            onPressed: () => _openSetbackSheet(context),
                            child: const Text(
                              'Reflect',
                              style: TextStyle(color: AppTheme.amber),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  // 1-Tap Default Pouch Log + Undo
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          key: const Key('log_default_pouch_btn'),
                          onPressed: () => _logPouch(context),
                          icon: const Icon(Icons.add_circle_outline_rounded),
                          label: Text(
                            defaultProduct != null
                                ? 'Log ${defaultProduct.name} (${defaultProduct.formattedMg})'
                                : 'Log Pouch',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      if (controller.lastLoggedEvent != null) ...[
                        const SizedBox(width: 8),
                        OutlinedButton(
                          key: const Key('undo_pouch_btn'),
                          onPressed: () async {
                            await controller.undoLastPouch();
                            if (mounted) setState(() => _undoPulseSeq++);
                          },
                          child: const Text('Undo'),
                        ),
                      ],
                    ],
                  ),
                  if (controller.products.length > 1) ...[
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final prod in controller.products)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ActionChip(
                                label: Text(
                                  '+ ${prod.name} (${prod.formattedMg})',
                                ),
                                onPressed: () =>
                                    _logPouch(context, product: prod),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  // Explicit daily confirmation (never infer abstinence from missing days)
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final status = snap.todayPouches == 0
                                ? DayTrackingStatus.confirmedZero
                                : DayTrackingStatus.complete;
                            await controller.setDayStatus(
                              snap.todayKey,
                              status,
                            );
                            if (mounted) setState(() => _confirmSealSeq++);
                          },
                          icon: Icon(
                            todayStatus.isConfirmedTracked
                                ? Icons.check_circle_rounded
                                : Icons.check_circle_outline_rounded,
                            size: 18,
                            color: todayStatus.isConfirmedTracked
                                ? AppTheme.mint
                                : AppTheme.textSecondary,
                          ),
                          label: Text(
                            todayStatus == DayTrackingStatus.confirmedZero
                                ? 'Confirmed Zero-Use'
                                : todayStatus == DayTrackingStatus.complete
                                ? 'Day Marked Complete'
                                : (snap.todayPouches == 0
                                      ? 'Confirm Zero-Use Day'
                                      : 'Confirm Day Complete'),
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Prominent Free Craving SOS Button
          InkWell(
            key: const Key('open_sos_btn'),
            onTap: onOpenSos,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.coralDim,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppTheme.coral.withValues(alpha: 0.55),
                ),
              ),
              child: const Row(
                children: [
                  Icon(Icons.bolt_rounded, color: AppTheme.coral, size: 28),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Craving SOS',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          'Breathing, delay timer, urge surfing & driving-safe reset • Always free',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: AppTheme.coral),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Compact Honest Progress Summary
          Row(
            children: [
              Expanded(
                child: _MiniStatCard(
                  label: 'Confirmed Savings',
                  value:
                      '${profile.currencySymbol}${snap.confirmedEstimatedSavings.toStringAsFixed(0)}',
                  sub:
                      '${snap.trackedDaysCount} tracked ${snap.trackedDaysCount == 1 ? 'day' : 'days'}',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MiniStatCard(
                  label: 'Zero-Use Streak',
                  value: '${snap.confirmedNicotineFreeStreakDays}d',
                  sub: '${snap.withinTargetStreakDays}d on target',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Actionable Current Freedom Rehearsal (S05.8)
          if (rehearsal != null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 52,
                          height: 52,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: DepouchMotionView(
                              assetId: DepouchMotionAsset.freedomRehearsal.id,
                              assetPath:
                                  DepouchMotionAsset.freedomRehearsal.assetPath,
                              artboardName: DepouchMotionAsset
                                  .freedomRehearsal
                                  .artboardName,
                              stateMachineName: DepouchMotionAsset
                                  .freedomRehearsal
                                  .stateMachineName,
                              fit: Fit.contain,
                              onBind: (vm, reduced) {
                                final w = MotionBindingWriter(vm);
                                w.setEnum(
                                  'rehearsalStatus',
                                  rehearsal.status.name,
                                );
                                w.setEnum(
                                  'outcome',
                                  rehearsal.outcomeNicotine.name,
                                );
                                w.setNumber(
                                  'difficulty',
                                  (rehearsal.difficulty ?? 3).toDouble(),
                                );
                                w.setBool('isPaused', false);
                                w.setBool('reducedMotion', reduced);
                                if (_rehearsalCompleteSeq >
                                    _appliedRehearsalCompleteSeq) {
                                  _appliedRehearsalCompleteSeq =
                                      _rehearsalCompleteSeq;
                                  w.fireTrigger('completeTransform');
                                }
                                return w.missing;
                              },
                              fallbackBuilder: (_) => Container(
                                decoration: BoxDecoration(
                                  color: AppTheme.mintDim,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppTheme.mint.withValues(alpha: 0.3),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.self_improvement_rounded,
                                  color: AppTheme.mint,
                                  size: 26,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                alignment: WrapAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'TODAY’S FREEDOM REHEARSAL',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.8,
                                      color: AppTheme.mint,
                                    ),
                                  ),
                                  Text(
                                    rehearsal.status.name.toUpperCase(),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                rehearsal.title,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      rehearsal.replacementRitual.isNotEmpty
                          ? rehearsal.replacementRitual
                          : rehearsal.description,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        if (rehearsal.status == RehearsalStatus.suggested)
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => controller.updateRehearsalStatus(
                                rehearsal: rehearsal,
                                status: RehearsalStatus.accepted,
                              ),
                              child: const Text('Accept'),
                            ),
                          )
                        else
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => _showCompleteRehearsalDialog(
                                context,
                                rehearsal,
                              ),
                              child: const Text('Log Outcome'),
                            ),
                          ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: () => controller.updateRehearsalStatus(
                            rehearsal: rehearsal,
                            status: RehearsalStatus.skipped,
                          ),
                          child: const Text('Skip'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],

          // 1 Relevant Personalized Insight (S07.3 — focused, never cluttered)
          if (proposals.isNotEmpty)
            Card(
              child: ListTile(
                leading: SizedBox(
                  width: 38,
                  height: 38,
                  child: DepouchMotionView(
                    assetId: DepouchMotionAsset.insightBeacon.id,
                    assetPath: DepouchMotionAsset.insightBeacon.assetPath,
                    artboardName: DepouchMotionAsset.insightBeacon.artboardName,
                    stateMachineName:
                        DepouchMotionAsset.insightBeacon.stateMachineName,
                    fit: Fit.contain,
                    onBind: (vm, reduced) {
                      final w = MotionBindingWriter(vm);
                      w.setEnum('insightType', 'adaptiveProposal');
                      w.setBool('hasUnread', true);
                      w.setBool('isPaused', false);
                      w.setBool('reducedMotion', reduced);
                      return w.missing;
                    },
                    fallbackBuilder: (_) => const Icon(
                      Icons.auto_graph_rounded,
                      color: AppTheme.sky,
                    ),
                  ),
                ),
                title: Text(
                  proposals.first.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  proposals.first.explanation,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppTheme.textSecondary),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => onJumpToTab(1),
              ),
            )
          else if (radar.hasAnyPatterns)
            Card(
              child: ListTile(
                leading: SizedBox(
                  width: 38,
                  height: 38,
                  child: DepouchMotionView(
                    assetId: DepouchMotionAsset.insightBeacon.id,
                    assetPath: DepouchMotionAsset.insightBeacon.assetPath,
                    artboardName: DepouchMotionAsset.insightBeacon.artboardName,
                    stateMachineName:
                        DepouchMotionAsset.insightBeacon.stateMachineName,
                    fit: Fit.contain,
                    onBind: (vm, reduced) {
                      final w = MotionBindingWriter(vm);
                      w.setEnum('insightType', 'cravingRadar');
                      w.setBool('hasUnread', true);
                      w.setBool('isPaused', false);
                      w.setBool('reducedMotion', reduced);
                      return w.missing;
                    },
                    fallbackBuilder: (_) =>
                        const Icon(Icons.radar_rounded, color: AppTheme.amber),
                  ),
                ),
                title: const Text(
                  'Craving Radar insight ready',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  radar.weekdayVsWeekendSummary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppTheme.textSecondary),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => onJumpToTab(2),
              ),
            ),
        ],
      ),
    );
  }
}

class _MiniStatCard extends StatelessWidget {
  const _MiniStatCard({
    required this.label,
    required this.value,
    required this.sub,
  });

  final String label;
  final String value;
  final String sub;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
            Text(
              sub,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
