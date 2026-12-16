import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/pouch_event.dart';
import '../models/user_profile.dart';
import '../motion/depouch_motion_contracts.dart';
import '../motion/depouch_motion_fallbacks.dart';
import '../motion/depouch_motion_view.dart';
import '../services/adaptive_planner_service.dart';
import '../services/entitlement_service.dart';
import '../services/metrics_engine.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/responsive_center.dart';

/// Plan tab: strategy selection, manual daily target override (free),
/// adaptive reduction proposals (Pro), 14-day schedule preview, plan revision
/// history, and non-commercial support resources (S02.5, S04.1–S04.5).
class PlanTab extends StatelessWidget {
  const PlanTab({
    super.key,
    required this.controller,
    required this.onOpenPaywall,
  });

  final AppController controller;
  final void Function(ProFeature feature) onOpenPaywall;

  void _showEditPlanSheet(BuildContext context, UserProfile profile) {
    var strategy = profile.strategy;
    var pace = profile.pace;
    var weeks = profile.taperWeeks;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final showTaperControls =
              strategy == GoalStrategy.gradualReduction ||
              strategy == GoalStrategy.strengthReduction ||
              strategy == GoalStrategy.targetDateQuit;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              18,
              20,
              24 + MediaQuery.of(ctx).viewPadding.bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Edit Reduction Plan',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Changing strategy updates future targets while preserving your historical logs and achievements.',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<GoalStrategy>(
                    initialValue: strategy,
                    decoration: const InputDecoration(labelText: 'Strategy'),
                    items: GoalStrategy.values
                        .map(
                          (s) =>
                              DropdownMenuItem(value: s, child: Text(s.label)),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setLocal(() => strategy = v);
                    },
                  ),
                  if (showTaperControls) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final p in PlanPace.values)
                          ChoiceChip(
                            label: Text(p.label),
                            selected: pace == p,
                            onSelected: (_) => setLocal(() {
                              pace = p;
                              weeks = MetricsEngine.recommendedTaperWeeks(
                                pace: p,
                                baselinePouchesPerDay:
                                    profile.baselinePouchesPerDay,
                              );
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      pace.description,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Target timeline'),
                        Text(
                          '$weeks weeks',
                          style: const TextStyle(
                            color: AppTheme.mint,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: weeks.toDouble(),
                      min: 2,
                      max: 16,
                      divisions: 14,
                      activeColor: AppTheme.mint,
                      onChanged: (v) => setLocal(() => weeks = v.round()),
                    ),
                  ],
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: () async {
                      await controller.updatePlanManually(
                        strategy: strategy,
                        pace: pace,
                        taperWeeks: weeks,
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    child: const Text('Save Plan Revision'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showManualTargetDialog(BuildContext context, int currentTarget) {
    var target = currentTarget;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: AppTheme.surface,
          title: const Text('Adjust Today’s Target'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$target pouches',
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.mint,
                ),
              ),
              Slider(
                value: target.toDouble(),
                min: 0,
                max: 30,
                divisions: 30,
                activeColor: AppTheme.mint,
                onChanged: (v) => setLocal(() => target = v.round()),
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
                await controller.setManualDailyTarget(
                  controller.todayKey,
                  target,
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Save Target'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = controller.profile;
    final snap = controller.progressSnapshot;
    if (profile == null || snap == null) return const SizedBox.shrink();

    final hasAdaptivePro = controller.entitlements.canAccess(
      ProFeature.adaptivePlans,
    );
    final readiness = controller.evidenceReadiness;
    final proposals = controller.activeProposals;

    // Next 14 days preview
    final todayDate = DateTime(
      controller.nowLocal.year,
      controller.nowLocal.month,
      controller.nowLocal.day,
    );
    final upcoming = <({String dateKey, int? target})>[];
    for (var i = 0; i < 14; i++) {
      final d = MetricsEngine.addCalendarDays(todayDate, i);
      final key = PouchEvent.dateKeyFor(d);
      final persisted = controller.dailyTargets[key];
      final rev = MetricsEngine.revisionForDate(controller.planRevisions, key);
      final revStart = rev != null
          ? PouchEvent.parseDateKey(rev.effectiveDateKey)
          : profile.startDate;
      final dayIdx = MetricsEngine.calendarDaysBetween(revStart, d);
      final target =
          persisted?.targetPouches ??
          MetricsEngine.deterministicTargetForDay(
            strategy: rev?.strategy ?? profile.strategy,
            baselinePouchesPerDay:
                rev?.baselinePouchesPerDay ?? profile.baselinePouchesPerDay,
            taperWeeks: rev?.taperWeeks ?? profile.taperWeeks,
            pace: rev?.pace ?? profile.pace,
            dayIndex: dayIdx,
          );
      upcoming.add((dateKey: key, target: target));
    }

    return ResponsiveCenter(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        children: [
          const Text(
            'Plan',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 100,
            width: double.infinity,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: DepouchMotionView(
                assetId: DepouchMotionAsset.planReveal.id,
                assetPath: DepouchMotionAsset.planReveal.assetPath,
                artboardName: DepouchMotionAsset.planReveal.artboardName,
                stateMachineName:
                    DepouchMotionAsset.planReveal.stateMachineName,
                onBind: (vm, reduced) {
                  final w = MotionBindingWriter(vm);
                  w.setNumber('stepIndex', 3);
                  w.setEnum('strategy', profile.strategy.name);
                  w.setEnum('pace', profile.pace.name);
                  w.setNumber(
                    'selectedRoutineCount',
                    controller.habitContexts.length.toDouble(),
                  );
                  w.setBool('isCommitted', true);
                  w.setBool('isPaused', false);
                  w.setBool('reducedMotion', reduced);
                  return w.missing;
                },
                fallbackBuilder: (_) => UnboundStageFallback(
                  title: profile.strategy.label,
                  subtitle:
                      '${profile.pace.label} pace • ${profile.taperWeeks}w plan',
                  accent: AppTheme.violet,
                  icon: Icons.layers_rounded,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Active Strategy Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          profile.strategy.label,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.mint,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _showEditPlanSheet(context, profile),
                        child: const Text('Edit Plan'),
                      ),
                    ],
                  ),
                  Text(
                    '${profile.pace.label} pace • ${profile.taperWeeks} weeks • '
                    '${MetricsEngine.descriptiveHabitSummary(profile)}',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => _showManualTargetDialog(
                      context,
                      snap.todayTargetPouches ?? profile.baselinePouchesPerDay,
                    ),
                    icon: const Icon(Icons.tune_rounded, size: 18),
                    label: Text(
                      'Manual target for today: ${snap.todayTargetPouches?.toString() ?? 'Unrestricted'}',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Adaptive Reduction Proposals (S04.2–S04.5, Pro-gated)
          const Text(
            'Adaptive Proposals',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          if (!hasAdaptivePro)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          color: AppTheme.mint,
                          size: 18,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'DePouch Pro — Adaptive Planning',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Get explainable schedule proposals based on your confirmed adherence, craving intensity, and routine difficulty — always requiring your approval. Manual targets above remain free.',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () => onOpenPaywall(ProFeature.adaptivePlans),
                      child: const Text('Unlock Adaptive Plans'),
                    ),
                  ],
                ),
              ),
            )
          else if (!readiness.hasSufficientEvidence)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Building your recent evidence window',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      readiness.guidance,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else if (proposals.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  '${readiness.guidance}\nYour current schedule looks steady — no adjustment is needed right now.',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ),
            )
          else
            for (final prop in proposals) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        prop.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15.5,
                          color: AppTheme.sky,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        prop.explanation,
                        style: const TextStyle(fontSize: 13.5, height: 1.4),
                      ),
                      if (prop.evidenceSummary.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Basis: ${prop.evidenceSummary}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => controller.acceptProposal(prop),
                              child: const Text('Approve Change'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () => controller.rejectProposal(
                              prop,
                              reason: 'User kept current plan',
                            ),
                            child: const Text('Keep Current'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],

          const SizedBox(height: 16),
          const Text(
            '14-Day Target Schedule',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in upcoming)
                    Container(
                      width: 68,
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: item.dateKey == controller.todayKey
                              ? AppTheme.mint
                              : AppTheme.border,
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            item.dateKey.substring(5),
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            item.target != null ? '${item.target}' : '—',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),

          if (controller.planRevisions.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'Plan Revision History',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            for (final rev in controller.planRevisions.reversed.take(5))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    dense: true,
                    title: Text(
                      '${rev.effectiveDateKey} • ${rev.strategy.label}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${rev.rationale} (${rev.taperWeeks}w, ${rev.pace.label})',
                      style: const TextStyle(color: AppTheme.textSecondary),
                    ),
                  ),
                ),
              ),
          ],

          const SizedBox(height: 16),
          const Text(
            'Cessation Support Resources',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          for (final res in AdaptivePlannerService.professionalSupportResources)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  title: Text(
                    res.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    res.description,
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => launchUrl(
                    Uri.parse(res.url),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
