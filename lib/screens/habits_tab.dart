import 'package:material_ui/material_ui.dart';

import '../models/habit_models.dart';
import '../motion/depouch_motion_contracts.dart';
import '../motion/depouch_motion_fallbacks.dart';
import '../motion/depouch_motion_view.dart';
import '../services/craving_intelligence_service.dart';
import '../services/entitlement_service.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/habit_association_visuals.dart';
import '../widgets/habit_atlas_canvas.dart';
import '../widgets/responsive_center.dart';

/// Habits tab: Interactive native Flutter Habit Atlas + accessible List toggle,
/// Routine detail/logging, Freedom Rehearsals, Personal Coping Playbook,
/// and Craving Radar (S02.6, S05.1–S05.8, S06.2–S06.7).
class HabitsTab extends StatefulWidget {
  const HabitsTab({
    super.key,
    required this.controller,
    required this.onOpenPaywall,
    required this.onLaunchExperimentSos,
  });

  final AppController controller;
  final void Function(ProFeature feature) onOpenPaywall;
  final void Function(String? strategyId, String? contextId, bool isExperiment)
  onLaunchExperimentSos;

  @override
  State<HabitsTab> createState() => _HabitsTabState();
}

class _HabitsTabState extends State<HabitsTab> {
  bool _showListAlternative = false;
  String? _selectedContextId;

  void _showAddRoutineDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final objectiveCtrl = TextEditingController();
    String? errorText;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: AppTheme.surface,
          title: const Text('Add Custom Routine'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: 'Routine name (e.g. Evening Walk)',
                  errorText: errorText,
                ),
                onChanged: (_) {
                  if (errorText != null) setLocal(() => errorText = null);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: objectiveCtrl,
                decoration: const InputDecoration(
                  labelText: 'Practice objective (optional)',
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
                final name = nameCtrl.text.trim();
                if (name.isEmpty) {
                  setLocal(() => errorText = 'Enter a routine name');
                  return;
                }
                final nowUtc = DateTime.now().toUtc();
                await widget.controller.addOrUpdateHabitContext(
                  HabitContext(
                    id: 'routine_custom_${nowUtc.microsecondsSinceEpoch}',
                    name: name,
                    iconKey: 'star',
                    category: 'custom',
                    isCustom: true,
                    practiceObjective: objectiveCtrl.text.trim().isEmpty
                        ? null
                        : objectiveCtrl.text.trim(),
                    progressionState: HabitProgressionState.identified,
                    createdAtUtc: nowUtc,
                    updatedAtUtc: nowUtc,
                  ),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Add Routine'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      nameCtrl.dispose();
      objectiveCtrl.dispose();
    });
  }

  void _showLogExperienceDialog(BuildContext context, HabitContext routine) {
    var outcome = NicotineOutcome.noUse;
    var intensity = 4;
    var difficulty = 3;
    final notesCtrl = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: AppTheme.surface,
          title: Text('Log ${routine.name}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                Text('Difficulty: $difficulty / 5'),
                Slider(
                  value: difficulty.toDouble(),
                  min: 1,
                  max: 5,
                  divisions: 4,
                  activeColor: AppTheme.amber,
                  onChanged: (v) => setLocal(() => difficulty = v.round()),
                ),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'What helped? (optional)',
                  ),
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
                await widget.controller.logRoutineExperience(
                  context: routine,
                  outcome: outcome,
                  cravingIntensity: intensity,
                  difficulty: difficulty,
                  notes: notesCtrl.text.trim().isEmpty
                      ? null
                      : notesCtrl.text.trim(),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Save Experience'),
            ),
          ],
        ),
      ),
    ).whenComplete(notesCtrl.dispose);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final contexts = c.habitContexts;
    final evidenceMap = c.habitEvidenceByContext;
    final selectedCtx = contexts.isEmpty
        ? null
        : contexts.firstWhere(
            (ctx) => ctx.id == _selectedContextId,
            orElse: () => contexts.first,
          );
    final selectedEvidence = selectedCtx != null
        ? evidenceMap[selectedCtx.id]
        : null;

    final hasPlaybookPro = c.entitlements.canAccess(
      ProFeature.copingPlaybookAndExperiments,
    );
    final hasRadarPro = c.entitlements.canAccess(
      ProFeature.advancedAtlasAndRadar,
    );
    final playbook = c.copingPlaybook;
    final radar = c.cravingRadar;

    return ResponsiveCenter(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Habit Atlas',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                ),
              ),
              Row(
                children: [
                  IconButton(
                    tooltip: _showListAlternative
                        ? 'Show Atlas Constellation'
                        : 'Show Accessible List View',
                    onPressed: () => setState(
                      () => _showListAlternative = !_showListAlternative,
                    ),
                    icon: Icon(
                      _showListAlternative
                          ? Icons.hub_rounded
                          : Icons.view_list_rounded,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Add Custom Routine',
                    onPressed: () => _showAddRoutineDialog(context),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
            ],
          ),
          const Text(
            'Reclaim recurring situations one confirmed experience at a time.',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 12),

          // Interactive Constellation OR Accessible List Alternative (S05.4)
          if (!_showListAlternative)
            HabitAtlasCanvas(
              contexts: contexts,
              selectedId: selectedCtx?.id,
              onSelect: (ctx) => setState(() => _selectedContextId = ctx.id),
            )
          else
            Column(
              children: [
                for (final ctx in contexts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: ListTile(
                        selected: ctx.id == selectedCtx?.id,
                        leading: RoutineAvatar(routine: ctx, size: 40),
                        title: Text(
                          ctx.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          ctx.progressionState.label,
                          style: const TextStyle(color: AppTheme.textSecondary),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () =>
                            setState(() => _selectedContextId = ctx.id),
                      ),
                    ),
                  ),
              ],
            ),

          // Selected Routine Detail Card
          if (selectedCtx != null && selectedEvidence != null) ...[
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        RoutineAvatar(routine: selectedCtx, size: 44),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            selectedCtx.name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: HabitAtlasCanvas.colorForState(
                              selectedEvidence.state,
                            ).withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            selectedEvidence.state.label,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: HabitAtlasCanvas.colorForState(
                                selectedEvidence.state,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    RoutineProgressionStepper(state: selectedEvidence.state),
                    const SizedBox(height: 10),
                    ExperienceRatioBar(
                      noUseCount: selectedEvidence.noUseCount,
                      usedCount: selectedEvidence.usedCount,
                      unknownCount: selectedEvidence.unknownCount,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      selectedEvidence.totalExperiences == 0
                          ? 'No routine experiences logged yet'
                          : '${selectedEvidence.noUseCount} nicotine-free • '
                                '${selectedEvidence.usedCount} used'
                                '${selectedEvidence.averageCravingIntensity != null ? ' • Avg urge ${selectedEvidence.averageCravingIntensity!.toStringAsFixed(1)}/10' : ''}',
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      selectedEvidence.basisExplanation,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                    if (selectedCtx.practiceObjective != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Objective: ${selectedCtx.practiceObjective}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.mint,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () =>
                                _showLogExperienceDialog(context, selectedCtx),
                            child: const Text('Log Routine Experience'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: () => widget.onLaunchExperimentSos(
                            null,
                            selectedCtx.id,
                            false,
                          ),
                          child: const Text('SOS'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],

          // Habit Association Breakdown (S12.2)
          const SizedBox(height: 14),
          HabitAssociationBreakdownCard(
            contexts: contexts,
            evidenceByContext: evidenceMap,
            pouchEvents: c.events,
            selectedContextId: selectedCtx?.id,
            onSelectContext: (ctx) =>
                setState(() => _selectedContextId = ctx.id),
          ),

          // Personal Coping Playbook (S06.2–S06.3)
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Personal Coping Playbook',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              if (hasPlaybookPro)
                TextButton(
                  onPressed: () {
                    final recs = CravingIntelligenceService.recommendStrategies(
                      sessions: c.copingSessions,
                      habitContextId: selectedCtx?.id,
                    );
                    widget.onLaunchExperimentSos(
                      recs.isNotEmpty ? recs.first.option.id : null,
                      selectedCtx?.id,
                      true,
                    );
                  },
                  child: const Text('Try Experiment'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (!hasPlaybookPro)
            _ProGateCard(
              title: 'DePouch Pro — Coping Playbook',
              description: 'Rank coping strategies by your own logged outcomes with honest sample-size notes and voluntary strategy experiments.',
              onUnlock: () =>
                  widget.onOpenPaywall(ProFeature.copingPlaybookAndExperiments),
            )
          else if (playbook.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Use Craving SOS and optionally record outcomes to build your personal Coping Playbook. No demo insights are fabricated.',
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                ),
              ),
            )
          else
            for (final entry in playbook.take(5)) ...[
              Card(
                child: ListTile(
                  title: Text(
                    entry.strategyName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${entry.noUseCount}/${entry.knownOutcomes} confirmed nicotine-free '
                    '(${entry.totalSessions} total sessions) • ${entry.limitationNote}',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  trailing: Text(
                    '${(entry.smoothedSuccessScore * 100).round()}%',
                    style: const TextStyle(
                      color: AppTheme.mint,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],

          // Craving Radar (S06.4)
          const SizedBox(height: 20),
          const Text(
            'Craving Radar',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          if (!hasRadarPro)
            _ProGateCard(
              title: 'DePouch Pro — Craving Radar',
              description: 'Discover recurring local time-of-day and weekday/weekend windows, separating recorded nicotine use from directly reported cravings.',
              onUnlock: () =>
                  widget.onOpenPaywall(ProFeature.advancedAtlasAndRadar),
            )
          else if (!radar.hasEstablishedPatterns)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  radar.hasAnyPatterns
                      ? 'Keep logging across multiple days to surface recurring time windows.'
                      : radar.evidenceNote,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ),
            )
          else ...[
            SizedBox(
              height: 170,
              width: double.infinity,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: DepouchMotionView(
                  assetId: DepouchMotionAsset.cravingRadar.id,
                  assetPath: DepouchMotionAsset.cravingRadar.assetPath,
                  artboardName: DepouchMotionAsset.cravingRadar.artboardName,
                  stateMachineName:
                      DepouchMotionAsset.cravingRadar.stateMachineName,
                  onBind: (vm, reduced) {
                    final w = MotionBindingWriter(vm);
                    w.setBool('hasAnyPatterns', radar.hasAnyPatterns);
                    w.setBool('showUseChannel', true);
                    w.setBool('showCravingChannel', true);
                    w.setNumber(
                      'peakWindowHour',
                      radar.cravingPatterns.isNotEmpty
                          ? radar.cravingPatterns.first.windowStartHour
                                .toDouble()
                          : -1,
                    );
                    w.setEnum(
                      'peakEvidenceLevel',
                      radar.cravingPatterns.isNotEmpty
                          ? radar.cravingPatterns.first.evidenceLevel.name
                          : 'none',
                    );
                    w.setBool('isPaused', false);
                    w.setBool('reducedMotion', reduced);

                    // Bind real user radar sectors (zero hardcoded demo peaks).
                    final sectorsList = vm.list('sectors');
                    if (sectorsList != null) {
                      final combined = [
                        ...radar.cravingPatterns,
                        ...radar.usePatterns,
                      ];
                      for (var i = 0; i < sectorsList.length; i++) {
                        final item = sectorsList.instanceAt(i);
                        if (i < combined.length) {
                          final pat = combined[i];
                          item.number('windowStartHour')?.value = pat
                              .windowStartHour
                              .toDouble();
                          final isCraving =
                              pat.source == RadarSignalSource.reportedCraving;
                          item.enumerator('useEvidence')?.value = isCraving
                              ? 'none'
                              : pat.evidenceLevel.name;
                          item.enumerator('cravingEvidence')?.value = isCraving
                              ? pat.evidenceLevel.name
                              : 'none';
                          item.number('intensityNorm')?.value =
                              (pat.sampleCount / 6.0).clamp(0.25, 1.0);
                        } else {
                          item.enumerator('useEvidence')?.value = 'none';
                          item.enumerator('cravingEvidence')?.value = 'none';
                          item.number('intensityNorm')?.value = 0.0;
                        }
                      }
                    }
                    return w.missing;
                  },
                  fallbackBuilder: (_) => UnboundStageFallback(
                    title: '24-Hour Craving Radar',
                    subtitle: radar.weekdayVsWeekendSummary,
                    accent: AppTheme.cyan,
                    icon: Icons.radar_rounded,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      radar.weekdayVsWeekendSummary,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      radar.evidenceNote,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            for (final w
                in [...radar.cravingPatterns, ...radar.usePatterns]
                    .where(
                      (p) => p.evidenceLevel != RadarEvidenceLevel.insufficient,
                    )
                    .take(6))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    leading: Icon(
                      w.source == RadarSignalSource.reportedCraving
                          ? Icons.bolt_rounded
                          : Icons.schedule_rounded,
                      color: w.source == RadarSignalSource.reportedCraving
                          ? AppTheme.coral
                          : AppTheme.amber,
                    ),
                    title: Text(
                      '${w.windowLabel} (${w.dayGroup}) • ${w.source.label}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    subtitle: Text(
                      '${w.evidenceLevel.label} (${w.sampleCount} ${w.sampleCount == 1 ? 'event' : 'events'} across ${w.distinctDays} ${w.distinctDays == 1 ? 'day' : 'days'})',
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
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
}

class _ProGateCard extends StatelessWidget {
  const _ProGateCard({
    required this.title,
    required this.description,
    required this.onUnlock,
  });

  final String title;
  final String description;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  color: AppTheme.mint,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              description,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: onUnlock,
              child: const Text('Explore DePouch Pro'),
            ),
          ],
        ),
      ),
    );
  }
}
