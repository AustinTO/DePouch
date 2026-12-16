import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:rive/rive.dart';

import '../models/coping_models.dart';
import '../models/habit_models.dart';
import '../models/pouch_event.dart';
import '../motion/depouch_motion_contracts.dart';
import '../motion/depouch_motion_fallbacks.dart';
import '../motion/depouch_motion_view.dart';
import '../theme/app_theme.dart';

class SosExerciseOption {
  const SosExerciseOption({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.guidance,
    required this.safeWhileDriving,
  });

  final String id;
  final String name;
  final String subtitle;
  final String guidance;
  final bool safeWhileDriving;
}

/// Immediate, always-free Craving SOS sheet (S02.7, S06.1).
/// Supports breathing, adjustable delay timers, urge surfing, grounding,
/// movement, replacement rituals, personal motivation, and a non-distracting
/// driving-safe mode.
class SosSheet extends StatefulWidget {
  const SosSheet({
    super.key,
    required this.contexts,
    required this.motivationSummary,
    required this.onSaveSession,
    this.recommendedStrategyId,
    this.initialContextId,
    this.isExperiment = false,
  });

  final List<HabitContext> contexts;
  final String motivationSummary;
  final Future<void> Function(CopingSession session) onSaveSession;
  final String? recommendedStrategyId;
  final String? initialContextId;
  final bool isExperiment;

  static const List<SosExerciseOption> exercises = [
    SosExerciseOption(
      id: 'physiological_sigh',
      name: 'Physiological Sigh',
      subtitle: 'Double inhale through nose, long slow exhale',
      guidance: 'Inhale deeply through your nose, take a second short top-up inhale, then exhale slowly through your mouth for twice as long.',
      safeWhileDriving: false,
    ),
    SosExerciseOption(
      id: 'delay_timer',
      name: 'Delay Timer',
      subtitle: 'Ride out the 3–5 minute craving wave',
      guidance: 'You do not have to decide forever — just wait until the timer finishes. Most acute urges peak and soften within a few minutes.',
      safeWhileDriving: false,
    ),
    SosExerciseOption(
      id: 'urge_surfing',
      name: 'Urge Surfing',
      subtitle: 'Notice the sensation without acting on it',
      guidance: 'Locate where you feel the urge (jaw, chest, restlessness). Rate it 1–10 and watch it rise, crest, and subside like a wave.',
      safeWhileDriving: false,
    ),
    SosExerciseOption(
      id: 'grounding_54321',
      name: '5-4-3-2-1 Grounding',
      subtitle: 'Anchor attention to your surroundings',
      guidance: 'Name 5 things you see, 4 you feel, 3 you hear, 2 you smell, and 1 steady breath.',
      safeWhileDriving: false,
    ),
    SosExerciseOption(
      id: 'movement_reset',
      name: '2-Min Movement',
      subtitle: 'Stand up, stretch, or walk to break the cue',
      guidance: 'Change your physical posture or room right now. Walk to get water, roll your shoulders, or do 15 bodyweight squats.',
      safeWhileDriving: false,
    ),
    SosExerciseOption(
      id: 'cold_water_mint',
      name: 'Mint / Water Ritual',
      subtitle: 'Give your mouth a clean sensory reset',
      guidance: 'Sip cold water, chew sugar-free mint gum, or use a toothpick/lozenge to satisfy the oral cue without nicotine.',
      safeWhileDriving: true,
    ),
    SosExerciseOption(
      id: 'hands_free_driving_reset',
      name: 'Eyes-On-Road Reset',
      subtitle: 'Non-distracting guidance for driving',
      guidance: 'Keep your eyes on the road and hands on the wheel. Take slow nasal exhales, loosen your grip, and wait until you arrive before making any decision.',
      safeWhileDriving: true,
    ),
    SosExerciseOption(
      id: 'personal_motivation',
      name: 'Why I Started',
      subtitle: 'Reconnect with your own reason',
      guidance: 'Read your personal reason slowly. Ask: will one pouch actually solve what I am feeling right now, or restart the loop?',
      safeWhileDriving: false,
    ),
    SosExerciseOption(
      id: 'focus_distraction',
      name: 'Quick Focus Shift',
      subtitle: 'Redirect attention for 2–3 minutes',
      guidance: 'Spend 2–3 minutes on a quick mental puzzle, message a friend, or tidy one small surface until the cue fades.',
      safeWhileDriving: false,
    ),
    SosExerciseOption(
      id: 'tactile_unravel',
      name: 'UNRAVEL',
      subtitle: 'Loosen intertwined tension fibers by touch',
      guidance: 'Drag slowly across the tangled fibers to comb and loosen them into calm parallel flow.',
      safeWhileDriving: false,
    ),
    SosExerciseOption(
      id: 'tactile_disperse',
      name: 'DISPERSE',
      subtitle: 'Separate and settle geometric fragments',
      guidance: 'Sweep across the clustered shards to release tension and watch them drift and settle.',
      safeWhileDriving: false,
    ),
    SosExerciseOption(
      id: 'tactile_ripple',
      name: 'RIPPLE',
      subtitle: 'Touch-driven harmonic wave propagation',
      guidance: 'Tap or glide across the obsidian surface to send calm cyan ripples outward.',
      safeWhileDriving: false,
    ),
    SosExerciseOption(
      id: 'tactile_unbind',
      name: 'UNBIND',
      subtitle: 'Gradually open a geometric tension cage',
      guidance: 'Touch and trace the outer facets to unlock and release the inner core.',
      safeWhileDriving: false,
    ),
  ];

  @override
  State<SosSheet> createState() => _SosSheetState();
}

class _SosSheetState extends State<SosSheet> {
  late String _strategyId;
  String? _contextId;
  bool _drivingSafeMode = false;
  int _selectedDurationSec = 60;
  int _remainingSec = 60;
  bool _running = false;
  bool _completed = false;
  Timer? _timer;
  late DateTime _startedAtUtc;

  int? _intensityBefore;
  int? _intensityAfter;
  int? _helpfulness;
  NicotineOutcome _outcome = NicotineOutcome.unknown;
  final _customStrategyCtrl = TextEditingController();
  ViewModelInstanceTrigger? _toolCalmedTrigger;
  bool _tactileCalmed = false;

  void _onToolCalmed(bool _) {
    if (!mounted || _tactileCalmed) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _tactileCalmed = true;
      _completed = true;
    });
  }

  void _onCopingViewModelReady(ViewModelInstance vm) {
    _toolCalmedTrigger?.removeListener(_onToolCalmed);
    _toolCalmedTrigger = vm.trigger('toolCalmed');
    _toolCalmedTrigger?.addListener(_onToolCalmed);
  }

  static String _normalizeStrategyId(String? raw) {
    return switch (raw) {
      'replacement_ritual' => 'cold_water_mint',
      'driving_safe_reset' => 'hands_free_driving_reset',
      'personal_reminder' => 'personal_motivation',
      null || '' => 'physiological_sigh',
      _ => raw,
    };
  }

  @override
  void initState() {
    super.initState();
    _startedAtUtc = DateTime.now().toUtc();
    _strategyId = _normalizeStrategyId(widget.recommendedStrategyId);
    _contextId = widget.initialContextId;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _toolCalmedTrigger?.removeListener(_onToolCalmed);
    _toolCalmedTrigger = null;
    _customStrategyCtrl.dispose();
    super.dispose();
  }

  SosExerciseOption get _activeExercise {
    return SosSheet.exercises.firstWhere(
      (e) => e.id == _strategyId,
      orElse: () => SosSheet.exercises.first,
    );
  }

  void _startOrPauseTimer() {
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
      return;
    }
    if (_remainingSec <= 0 || _completed) {
      _remainingSec = _selectedDurationSec;
      _completed = false;
    }
    HapticFeedback.lightImpact();
    setState(() => _running = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_remainingSec <= 1) {
        t.cancel();
        HapticFeedback.mediumImpact();
        setState(() {
          _remainingSec = 0;
          _running = false;
          _completed = true;
        });
      } else {
        setState(() => _remainingSec--);
      }
    });
  }

  CopingLabToolMode? get _tactileToolMode {
    switch (_strategyId) {
      case 'tactile_unravel':
        return CopingLabToolMode.unravel;
      case 'tactile_disperse':
        return CopingLabToolMode.disperse;
      case 'tactile_ripple':
        return CopingLabToolMode.ripple;
      case 'tactile_unbind':
        return CopingLabToolMode.unbind;
      default:
        return null;
    }
  }

  String _cravingBreathPhaseWire() {
    if (!_running) return 'idle';
    final elapsed = _selectedDurationSec - _remainingSec;
    final cycle = elapsed % 12;
    if (cycle < 3) return 'inhale';
    if (cycle < 4) return 'inhaleTopUp';
    if (cycle < 6) return 'hold';
    return 'exhale';
  }

  String _formatClock(int sec) {
    final m = (sec ~/ 60).toString().padLeft(1, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _saveAndClose() async {
    _timer?.cancel();
    final nowLocal = DateTime.now();
    final nowUtc = nowLocal.toUtc();
    final customName = _customStrategyCtrl.text.trim();
    final useCustom = customName.isNotEmpty;
    final ctxMatch = widget.contexts.where((c) => c.id == _contextId).toList();

    final timerElapsed = _selectedDurationSec - _remainingSec;
    final elapsedSeconds = timerElapsed > 0
        ? timerElapsed
        : nowUtc.difference(_startedAtUtc).inSeconds.clamp(1, 3600);
    final session = CopingSession(
      id: 'sos_${nowUtc.microsecondsSinceEpoch}',
      startedAtUtc: _startedAtUtc,
      completedAtUtc: _completed ? nowUtc : null,
      localDateKey: PouchEvent.dateKeyFor(nowLocal),
      localHour: nowLocal.hour,
      localWeekday: nowLocal.weekday,
      habitContextId: _contextId,
      triggerLabel: ctxMatch.isNotEmpty ? ctxMatch.first.name : null,
      strategyId: useCustom
          ? 'custom_${customName.toLowerCase()}'
          : _activeExercise.id,
      strategyName: useCustom ? customName : _activeExercise.name,
      durationSeconds: elapsedSeconds,
      completed: _completed,
      intensityBefore: _intensityBefore,
      intensityAfter: _intensityAfter,
      helpfulness: _helpfulness,
      subsequentUse: _outcome,
      isExperiment: widget.isExperiment,
      createdAtUtc: nowUtc,
    );
    await widget.onSaveSession(session);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final visibleExercises = _drivingSafeMode
        ? SosSheet.exercises.where((e) => e.safeWhileDriving).toList()
        : SosSheet.exercises;
    final media = MediaQuery.of(context);
    final bottomInset = media.viewInsets.bottom + media.viewPadding.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Craving SOS',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                ),
                FilterChip(
                  label: const Text('Driving safe'),
                  selected: _drivingSafeMode,
                  onSelected: (v) {
                    setState(() {
                      _drivingSafeMode = v;
                      if (v && !_activeExercise.safeWhileDriving) {
                        _strategyId = 'hands_free_driving_reset';
                        _timer?.cancel();
                        _running = false;
                      }
                    });
                  },
                ),
                IconButton(
                  tooltip: 'Close SOS',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            if (_drivingSafeMode)
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.amberDim,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppTheme.amber.withValues(alpha: 0.5),
                  ),
                ),
                child: const Text(
                  'Driving-safe mode: interactive timers are hidden. Keep your eyes on the road, take slow exhales, and wait until you park.',
                  style: TextStyle(fontSize: 13, height: 1.4),
                ),
              ),
            const SizedBox(height: 12),
            if (!_drivingSafeMode) ...[
              SizedBox(
                height: _tactileToolMode != null ? 210 : 165,
                width: double.infinity,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: _tactileToolMode != null
                      ? DepouchMotionView(
                          key: ValueKey(
                            'coping_lab_${_tactileToolMode!.wireName}',
                          ),
                          assetId: DepouchMotionAsset.copingLab.id,
                          assetPath: DepouchMotionAsset.copingLab.assetPath,
                          artboardName:
                              DepouchMotionAsset.copingLab.artboardName,
                          stateMachineName:
                              DepouchMotionAsset.copingLab.stateMachineName,
                          driveTicker: true,
                          alwaysDraw: true,
                          onViewModelReady: _onCopingViewModelReady,
                          onPointerInteraction: () {
                            HapticFeedback.selectionClick();
                          },
                          onBind: (vm, reduced) {
                            final w = MotionBindingWriter(vm);
                            w.setEnum('toolMode', _tactileToolMode!.wireName);
                            w.setNumber(
                              'tensionLevel',
                              ((_intensityBefore ?? 6) / 10).clamp(0.0, 1.0),
                            );
                            w.setEnum('qualityTier', 'standard');
                            w.setBool('isPaused', false);
                            w.setBool('reducedMotion', reduced);
                            return w.missing;
                          },
                          fallbackBuilder: (_) => TactileCopingFallback(
                            mode: _tactileToolMode!,
                            tensionLevel: ((_intensityBefore ?? 6) / 10).clamp(
                              0.0,
                              1.0,
                            ),
                          ),
                        )
                      : DepouchMotionView(
                          assetId: DepouchMotionAsset.cravingWave.id,
                          assetPath: DepouchMotionAsset.cravingWave.assetPath,
                          artboardName:
                              DepouchMotionAsset.cravingWave.artboardName,
                          stateMachineName:
                              DepouchMotionAsset.cravingWave.stateMachineName,
                          driveTicker: true,
                          alwaysDraw: true,
                          onPointerInteraction: () {
                            HapticFeedback.selectionClick();
                          },
                          onBind: (vm, reduced) {
                            final w = MotionBindingWriter(vm);
                            w.setEnum(
                              'sosMode',
                              _strategyId == 'physiological_sigh'
                                  ? 'physiologicalSigh'
                                  : (_strategyId == 'delay_timer'
                                        ? 'delayTimer'
                                        : (_strategyId == 'grounding_54321'
                                              ? 'grounding'
                                              : 'urgeSurfing')),
                            );
                            w.setEnum('breathPhase', _cravingBreathPhaseWire());
                            w.setNumber(
                              'timerProgress',
                              _selectedDurationSec > 0
                                  ? ((_selectedDurationSec - _remainingSec) /
                                            _selectedDurationSec)
                                        .clamp(0.0, 1.0)
                                  : 0.0,
                            );
                            w.setNumber(
                              'urgeIntensity',
                              ((_intensityBefore ?? 6) / 10).clamp(0.0, 1.0),
                            );
                            w.setBool('isRunning', _running);
                            w.setBool('drivingSafeMode', _drivingSafeMode);
                            w.setEnum('qualityTier', 'standard');
                            w.setBool('isPaused', false);
                            w.setBool('reducedMotion', reduced);
                            return w.missing;
                          },
                          fallbackBuilder: (_) => UnboundStageFallback(
                            title: _activeExercise.name,
                            subtitle: _running
                                ? 'Breathe steady • ${_formatClock(_remainingSec)}'
                                : _activeExercise.subtitle,
                            accent: _running ? AppTheme.cyan : AppTheme.magenta,
                            icon: Icons.waves_rounded,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final ex in visibleExercises)
                  ChoiceChip(
                    label: Text(ex.name),
                    selected: _strategyId == ex.id,
                    onSelected: (_) => setState(() {
                      _strategyId = ex.id;
                      _tactileCalmed = false;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surfaceElevated,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppTheme.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _activeExercise.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.mint,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _activeExercise.id == 'personal_motivation'
                        ? '${_activeExercise.guidance}\n\nYour reason: ${widget.motivationSummary}'
                        : _activeExercise.guidance,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  if (!_drivingSafeMode) ...[
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Wrap(
                          spacing: 6,
                          children: [
                            for (final sec in [60, 180, 300])
                              ChoiceChip(
                                label: Text(sec == 60 ? '1m' : '${sec ~/ 60}m'),
                                selected: _selectedDurationSec == sec,
                                onSelected: (_) {
                                  _timer?.cancel();
                                  setState(() {
                                    _selectedDurationSec = sec;
                                    _remainingSec = sec;
                                    _running = false;
                                    _completed = false;
                                  });
                                },
                              ),
                          ],
                        ),
                        Text(
                          _formatClock(_remainingSec),
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: _startOrPauseTimer,
                      icon: Icon(
                        _running
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
                      label: Text(
                        _completed
                            ? 'Restart Timer'
                            : (_running ? 'Pause' : 'Start Delay Timer'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Optional quick check-in (helps build your personal Coping Playbook)',
              style: TextStyle(
                fontSize: 12.5,
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final ctx in widget.contexts.take(8))
                  ChoiceChip(
                    label: Text(ctx.name),
                    selected: _contextId == ctx.id,
                    onSelected: (sel) =>
                        setState(() => _contextId = sel ? ctx.id : null),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    initialValue: _intensityBefore,
                    decoration: const InputDecoration(
                      labelText: 'Urge before',
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Skip')),
                      for (var i = 1; i <= 10; i++)
                        DropdownMenuItem(value: i, child: Text('$i / 10')),
                    ],
                    onChanged: (v) => setState(() => _intensityBefore = v),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    initialValue: _intensityAfter,
                    decoration: const InputDecoration(
                      labelText: 'Urge after',
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Skip')),
                      for (var i = 1; i <= 10; i++)
                        DropdownMenuItem(value: i, child: Text('$i / 10')),
                    ],
                    onChanged: (v) => setState(() => _intensityAfter = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<NicotineOutcome>(
                    initialValue: _outcome,
                    decoration: const InputDecoration(
                      labelText: 'Outcome',
                      isDense: true,
                    ),
                    items: NicotineOutcome.values
                        .map(
                          (o) =>
                              DropdownMenuItem(value: o, child: Text(o.label)),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _outcome = v);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    initialValue: _helpfulness,
                    decoration: const InputDecoration(
                      labelText: 'Helpful?',
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Skip')),
                      for (var i = 1; i <= 5; i++)
                        DropdownMenuItem(value: i, child: Text('$i / 5')),
                    ],
                    onChanged: (v) => setState(() => _helpfulness = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _customStrategyCtrl,
              decoration: const InputDecoration(
                labelText: 'Or log a custom strategy (optional)',
                isDense: true,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Close'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: _saveAndClose,
                    child: const Text('Save Session'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
