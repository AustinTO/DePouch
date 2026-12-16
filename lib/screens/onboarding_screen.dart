import 'package:material_ui/material_ui.dart';

import '../models/habit_models.dart';
import '../models/user_profile.dart';
import '../motion/depouch_motion_contracts.dart';
import '../motion/depouch_motion_fallbacks.dart';
import '../motion/depouch_motion_view.dart';
import '../services/habit_atlas_service.dart';
import '../services/metrics_engine.dart';
import '../theme/app_theme.dart';
import '../widgets/habit_atlas_canvas.dart';
import '../widgets/responsive_center.dart';

/// Result returned when the user completes onboarding (S02.8).
class OnboardingResult {
  const OnboardingResult({
    required this.profile,
    required this.defaultProductName,
    required this.selectedRoutineIds,
  });

  final UserProfile profile;
  final String defaultProductName;
  final List<String> selectedRoutineIds;
}

/// Progressive 4-step onboarding supporting tracking-first, gradual reduction,
/// strength step-down, target-date quit, immediate cessation, and already-quit users.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onCompleted});

  final Future<void> Function(OnboardingResult result) onCompleted;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  static const _stepsCount = 4;
  int _step = 0;
  bool _submitting = false;
  late final AnimationController _dissolveController;
  bool _strategySelected = false;
  bool _advanceAfterDissolve = false;
  bool _pouchReady = false;
  int _planPulseSeq = 0;
  int _appliedPlanPulseSeq = 0;
  int _lastPlanStep = 0;

  GoalStrategy _strategy = GoalStrategy.gradualReduction;
  int _pouchesPerDay = 8;
  double _mgPerPouch = 6.0;
  int _pouchesPerCan = 15;
  double _canPrice = 6.50;
  String _currency = 'USD';
  final TextEditingController _productNameController = TextEditingController(
    text: 'Daily Pouch',
  );
  final TextEditingController _customMgController = TextEditingController();

  QuitMotivation _motivation = QuitMotivation.freedom;
  final Set<String> _selectedRoutineIds = {
    HabitAtlasService.morningCoffeeId,
    HabitAtlasService.deepWorkId,
    HabitAtlasService.highStressId,
  };
  PlanPace _pace = PlanPace.steady;
  int _taperWeeks = 6;
  bool _timelineManuallyAdjusted = false;
  bool _enableReminders = false;
  String? _previewSelectedRoutineId;
  CopingLabToolMode _previewTactileMode = CopingLabToolMode.unravel;

  static const _routineChoices = [
    (HabitAtlasService.morningCoffeeId, 'Morning Coffee'),
    (HabitAtlasService.commuteDrivingId, 'Commute / Driving'),
    (HabitAtlasService.deepWorkId, 'Deep Work'),
    (HabitAtlasService.afterMealsId, 'After Meals'),
    (HabitAtlasService.highStressId, 'High Stress'),
    (HabitAtlasService.gamingId, 'Gaming'),
    (HabitAtlasService.socializingId, 'Socializing'),
    (HabitAtlasService.boredomScrollingId, 'Boredom / Scrolling'),
    (HabitAtlasService.wakingUpId, 'Waking Up'),
    (HabitAtlasService.workBreaksId, 'Work Breaks'),
  ];

  static const _mgPresets = [1.5, 3.0, 4.0, 6.0, 8.0, 9.0, 12.0];
  static const _canSizes = [15, 20, 24];
  static const _currencies = ['USD', 'CAD', 'EUR', 'GBP', 'SEK', 'NOK', 'AUD'];

  @override
  void initState() {
    super.initState();
    _dissolveController = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && _advanceAfterDissolve) {
          setState(() {
            _advanceAfterDissolve = false;
            _step = 1;
          });
        }
      });
  }

  void _startSlowDissolve() {
    _pouchReady = true;
    if (_strategySelected || MediaQuery.disableAnimationsOf(context)) return;
    _dissolveController.animateTo(
      0.36,
      duration: const Duration(seconds: 12),
      curve: Curves.easeOut,
    );
  }

  void _triggerRapidDissolve() {
    if (_strategySelected) return;
    _strategySelected = true;
    if (!_pouchReady || MediaQuery.disableAnimationsOf(context)) {
      _dissolveController.value = 1;
      return;
    }
    _dissolveController.animateTo(
      1,
      duration: const Duration(milliseconds: 480),
      curve: Curves.easeInOut,
    );
  }

  void _continue() {
    if (_step == _stepsCount - 1) {
      _finish();
      return;
    }
    if (_step == 0 &&
        _pouchReady &&
        _dissolveController.value < 1 &&
        !MediaQuery.disableAnimationsOf(context)) {
      setState(() {
        _advanceAfterDissolve = true;
        _triggerRapidDissolve();
      });
      return;
    }
    setState(() => _step++);
  }

  int _recommendedTaperWeeks(PlanPace pace, int pouchesPerDay) =>
      MetricsEngine.recommendedTaperWeeks(
        pace: pace,
        baselinePouchesPerDay: pouchesPerDay,
      );

  int _baselineNodeCount() {
    final daily = (_pouchesPerDay / 3).round();
    final strength = _mgPerPouch >= 8 ? 2 : (_mgPerPouch >= 4 ? 1 : 0);
    final can = _pouchesPerCan >= 20 ? 1 : 0;
    return (daily + strength + can).clamp(1, 12);
  }

  String _dissolveStageFor(double progress) {
    if (progress <= 0.02) return 'intact';
    if (progress < 0.2) return 'tension';
    if (progress < 0.45) return 'separating';
    if (progress < 0.75) return 'dissolving';
    if (progress < 0.95) return 'released';
    return 'dispersed';
  }

  @override
  void dispose() {
    _dissolveController.dispose();
    _productNameController.dispose();
    _customMgController.dispose();
    super.dispose();
  }

  UserProfile _buildDraftProfile() {
    final nowLocal = DateTime.now();
    final nowUtc = nowLocal.toUtc();
    return UserProfile(
      strategy: _strategy,
      baselinePouchesPerDay: _pouchesPerDay,
      baselineMgPerPouch: _mgPerPouch,
      baselineCanPrice: _canPrice,
      baselinePouchesPerCan: _pouchesPerCan,
      currencyCode: _currency,
      startDate: nowLocal,
      primaryMotivation: _motivation,
      motivations: [_motivation],
      pace: _pace,
      taperWeeks: _taperWeeks,
      notificationsEnabled: _enableReminders,
      dailyCheckinMin: 20 * 60,
      discreetNotifications: true,
      createdAtUtc: nowUtc,
      updatedAtUtc: nowUtc,
    );
  }

  Future<void> _finish() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    final profile = _buildDraftProfile();
    final name = _productNameController.text.trim().isEmpty
        ? '${_mgPerPouch == _mgPerPouch.roundToDouble() ? _mgPerPouch.toInt() : _mgPerPouch} mg Pouch'
        : _productNameController.text.trim();
    await widget.onCompleted(
      OnboardingResult(
        profile: profile,
        defaultProductName: name,
        selectedRoutineIds: _selectedRoutineIds.toList(),
      ),
    );
    if (mounted) setState(() => _submitting = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: ResponsiveCenter(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    if (_step > 0)
                      IconButton(
                        tooltip: 'Back',
                        onPressed: () {
                          setState(() => _step--);
                          if (_step == 0) {
                            _pouchReady = false;
                            _strategySelected = false;
                            _dissolveController.reset();
                          } else {
                            _planPulseSeq++;
                          }
                        },
                        icon: const Icon(Icons.arrow_back_rounded),
                      )
                    else
                      const SizedBox(width: 48),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: (_step + 1) / _stepsCount,
                          minHeight: 6,
                          backgroundColor: AppTheme.surfaceElevated,
                          color: AppTheme.mint,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${_step + 1}/$_stepsCount',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  children: [
                    SizedBox(
                      height: 132,
                      width: double.infinity,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: _step == 0
                            ? AnimatedBuilder(
                                animation: _dissolveController,
                                builder: (context, _) {
                                  final p = _dissolveController.value.clamp(
                                    0.0,
                                    1.0,
                                  );
                                  return DepouchMotionView(
                                    assetId:
                                        DepouchMotionAsset.pouchDissolution.id,
                                    assetPath: DepouchMotionAsset
                                        .pouchDissolution
                                        .assetPath,
                                    artboardName: DepouchMotionAsset
                                        .pouchDissolution
                                        .artboardName,
                                    stateMachineName: DepouchMotionAsset
                                        .pouchDissolution
                                        .stateMachineName,
                                    driveTicker: true,
                                    alwaysDraw: true,
                                    onViewModelReady: (_) =>
                                        _startSlowDissolve(),
                                    onBind: (vm, reduced) {
                                      final w = MotionBindingWriter(vm);
                                      w.setEnum('stage', _dissolveStageFor(p));
                                      w.setNumber('dissolutionProgress', p);
                                      w.setBool('useContinuousProgress', true);
                                      w.setNumber(
                                        'tensionIntensity',
                                        _strategySelected
                                            ? 0.95
                                            : 0.2 + p * 0.5,
                                      );
                                      w.setBool('interactiveScrub', false);
                                      w.setBool('isPaused', reduced || p >= 1);
                                      w.setBool('reducedMotion', reduced);
                                      return w.missing;
                                    },
                                    fallbackBuilder: (_) =>
                                        const UnboundStageFallback(
                                          title: 'DePouch: UNBOUND',
                                          subtitle: 'Release the pattern at your pace',
                                          accent: AppTheme.cyan,
                                          icon: Icons.grain_rounded,
                                        ),
                                  );
                                },
                              )
                            : DepouchMotionView(
                                assetId: DepouchMotionAsset.planReveal.id,
                                assetPath:
                                    DepouchMotionAsset.planReveal.assetPath,
                                artboardName:
                                    DepouchMotionAsset.planReveal.artboardName,
                                stateMachineName: DepouchMotionAsset
                                    .planReveal
                                    .stateMachineName,
                                onBind: (vm, reduced) {
                                  final w = MotionBindingWriter(vm);
                                  // 2/4 (_step==1): bottom plane only + baseline node count.
                                  // 3/4 (_step==2): all 3 planes lit + selected cue nodes.
                                  // 4/4 (_step==3): committed seal + assemble pulse.
                                  final visualStep = _step == 1
                                      ? 0.0
                                      : _step.toDouble();
                                  final nodeCount = _step == 1
                                      ? _baselineNodeCount().toDouble()
                                      : _selectedRoutineIds.length.toDouble();
                                  w.setNumber('stepIndex', visualStep);
                                  w.setEnum('strategy', _strategy.name);
                                  w.setEnum('pace', _pace.name);
                                  w.setNumber(
                                    'selectedRoutineCount',
                                    nodeCount,
                                  );
                                  w.setBool('isCommitted', _step >= 3);
                                  w.setBool('isPaused', false);
                                  w.setBool('reducedMotion', reduced);
                                  if (_lastPlanStep != _step) {
                                    _lastPlanStep = _step;
                                    _planPulseSeq++;
                                  }
                                  if (_planPulseSeq > _appliedPlanPulseSeq) {
                                    _appliedPlanPulseSeq = _planPulseSeq;
                                    w.fireTrigger('assemblePlan');
                                  }
                                  return w.missing;
                                },
                                fallbackBuilder: (_) => UnboundStageFallback(
                                  title: 'Your Personalized Plan',
                                  subtitle:
                                      '${_strategy.label} • ${_selectedRoutineIds.length} routines',
                                  accent: AppTheme.violet,
                                  icon: Icons.layers_rounded,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (_step == 0) _buildStrategyStep(),
                    if (_step == 1) _buildBaselineStep(),
                    if (_step == 2) _buildRoutinesStep(),
                    if (_step == 3) _buildPlanSummaryStep(),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: ElevatedButton(
                  onPressed: _submitting || _advanceAfterDissolve
                      ? null
                      : _continue,
                  child: _submitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.black,
                          ),
                        )
                      : Text(
                          _step < _stepsCount - 1
                              ? 'Continue'
                              : 'Start My Plan',
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStrategyStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Quit the habit,\nnot just the pouch.',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            height: 1.15,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Choose how you want to start. You can switch strategies anytime without losing your history.',
          style: TextStyle(color: AppTheme.textSecondary, fontSize: 14.5),
        ),
        const SizedBox(height: 18),
        for (final s in GoalStrategy.values) ...[
          InkWell(
            onTap: () => setState(() {
              _strategy = s;
              _triggerRapidDissolve();
            }),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _strategy == s
                    ? AppTheme.surfaceElevated
                    : AppTheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _strategy == s ? AppTheme.mint : AppTheme.border,
                  width: _strategy == s ? 1.6 : 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _strategy == s
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    color: _strategy == s
                        ? AppTheme.mint
                        : AppTheme.textSecondary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.label,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          s.description,
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildBaselineStep() {
    final isAlreadyQuit = _strategy == GoalStrategy.postQuitMaintenance;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Your current baseline',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          isAlreadyQuit
              ? 'Enter your previous typical product so we can estimate savings honestly on confirmed nicotine-free days.'
              : 'Used to build your default 1-tap pouch profile and realistic daily targets.',
          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 14),
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isAlreadyQuit ? 'Previous pouches per day' : 'Pouches per day',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              '$_pouchesPerDay / day',
              style: const TextStyle(
                color: AppTheme.mint,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
          ],
        ),
        Slider(
          value: _pouchesPerDay.clamp(1, 30).toDouble(),
          min: 1,
          max: 30,
          divisions: 29,
          activeColor: AppTheme.mint,
          onChanged: (v) => setState(() {
            _pouchesPerDay = v.round();
            if (!_timelineManuallyAdjusted) {
              _taperWeeks = _recommendedTaperWeeks(_pace, _pouchesPerDay);
            }
          }),
          onChangeEnd: (_) => setState(() => _planPulseSeq++),
        ),
        const SizedBox(height: 12),
        const Text(
          'Labeled strength per pouch (mg)',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        const Text(
          'Tracks labeled nicotine content — not absorbed dose.',
          style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final mg in _mgPresets)
              ChoiceChip(
                label: Text(
                  mg == mg.roundToDouble() ? '${mg.toInt()} mg' : '$mg mg',
                ),
                selected: (_mgPerPouch - mg).abs() < 0.01,
                onSelected: (_) => setState(() {
                  _mgPerPouch = mg;
                  _customMgController.clear();
                  _planPulseSeq++;
                }),
              ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _customMgController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Or enter custom mg (e.g. 4.5)',
          ),
          onChanged: (val) {
            final parsed = double.tryParse(val.trim());
            if (parsed != null && parsed > 0 && parsed <= 50) {
              setState(() => _mgPerPouch = parsed);
            }
          },
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _productNameController,
          decoration: const InputDecoration(
            labelText: 'Default product label (optional)',
            hintText: 'e.g. Mint 6mg',
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Pouches per can',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final size in _canSizes)
                        ChoiceChip(
                          label: Text('$size'),
                          selected: _pouchesPerCan == size,
                          onSelected: (_) => setState(() {
                            _pouchesPerCan = size;
                            _planPulseSeq++;
                          }),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 110,
              child: DropdownButtonFormField<String>(
                initialValue: _currency,
                decoration: const InputDecoration(labelText: 'Currency'),
                items: _currencies
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      _currency = v;
                      _planPulseSeq++;
                    });
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Typical price per can',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              '$_currency ${_canPrice.toStringAsFixed(2)}',
              style: const TextStyle(
                color: AppTheme.mint,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        Slider(
          value: _canPrice,
          min: 1.0,
          max: 25.0,
          divisions: 48,
          activeColor: AppTheme.mint,
          onChanged: (v) => setState(() => _canPrice = v),
          onChangeEnd: (_) => setState(() => _planPulseSeq++),
        ),
      ],
    );
  }

  Widget _buildRoutinesStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Your strongest cues',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        const Text(
          'Select the routines where you most often reach for a pouch. These seed your Habit Atlas.',
          style: TextStyle(color: AppTheme.textSecondary, fontSize: 14),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (id, label) in _routineChoices)
              FilterChip(
                label: Text(label),
                selected: _selectedRoutineIds.contains(id),
                onSelected: (selected) {
                  setState(() {
                    if (selected) {
                      _selectedRoutineIds.add(id);
                    } else {
                      _selectedRoutineIds.remove(id);
                    }
                    _planPulseSeq++;
                  });
                },
              ),
          ],
        ),
        const SizedBox(height: 22),
        const Text(
          'Primary reason for changing',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        for (final m in QuitMotivation.values) ...[
          InkWell(
            onTap: () => setState(() {
              _motivation = m;
              _planPulseSeq++;
            }),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _motivation == m
                    ? AppTheme.surfaceElevated
                    : AppTheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _motivation == m ? AppTheme.mint : AppTheme.border,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _motivation == m
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    color: _motivation == m
                        ? AppTheme.mint
                        : AppTheme.textSecondary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          m.subtitle,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  String _matchedCopingTip(String routineId) {
    if (routineId == HabitAtlasService.commuteDrivingId) {
      return 'Eyes-On-Road Reset & Mint/Water Ritual';
    }
    if (routineId == HabitAtlasService.highStressId) {
      return 'Physiological Sigh & UNRAVEL tactile release';
    }
    if (routineId == HabitAtlasService.morningCoffeeId) {
      return 'Delay Timer & Morning Coffee Rehearsal';
    }
    if (routineId == HabitAtlasService.deepWorkId) {
      return '90-second Urge Surf & Focus Reset';
    }
    if (routineId == HabitAtlasService.afterMealsId) {
      return '2-minute Walk or Gum Swap';
    }
    return 'Urge Surfing & Tactile Coping Lab';
  }

  List<HabitContext> _buildPreviewContexts() {
    final seeded = HabitAtlasService.seedDefaultRoutines(
      nowUtc: DateTime.now().toUtc(),
    );
    final selected = seeded
        .where((c) => _selectedRoutineIds.contains(c.id))
        .map(
          (c) => c.copyWith(progressionState: HabitProgressionState.identified),
        )
        .toList();
    return selected.isNotEmpty ? selected : seeded.take(4).toList();
  }

  Widget _buildPlanSummaryStep() {
    final draft = _buildDraftProfile();
    final day0Target = MetricsEngine.deterministicTargetForDay(
      strategy: draft.strategy,
      baselinePouchesPerDay: draft.baselinePouchesPerDay,
      taperWeeks: draft.taperWeeks,
      pace: draft.pace,
      dayIndex: 0,
    );
    final midDay = (draft.taperWeeks * 7) ~/ 2;
    final midTarget = MetricsEngine.deterministicTargetForDay(
      strategy: draft.strategy,
      baselinePouchesPerDay: draft.baselinePouchesPerDay,
      taperWeeks: draft.taperWeeks,
      pace: draft.pace,
      dayIndex: midDay,
    );
    final endTarget = MetricsEngine.deterministicTargetForDay(
      strategy: draft.strategy,
      baselinePouchesPerDay: draft.baselinePouchesPerDay,
      taperWeeks: draft.taperWeeks,
      pace: draft.pace,
      dayIndex: draft.taperWeeks * 7,
    );
    final showTaperControls =
        _strategy == GoalStrategy.gradualReduction ||
        _strategy == GoalStrategy.strengthReduction ||
        _strategy == GoalStrategy.targetDateQuit;
    final yearlySpend = draft.baselineYearlySpend.round();
    final monthlySpend = (draft.baselineYearlySpend / 12).round();
    final int projectedAnnualSavings;
    if (_strategy == GoalStrategy.trackingOnly) {
      projectedAnnualSavings = 0;
    } else if (_strategy == GoalStrategy.immediateCessation ||
        _strategy == GoalStrategy.postQuitMaintenance) {
      projectedAnnualSavings = yearlySpend;
    } else {
      var scheduledPouches = 0;
      for (var d = 0; d < 365; d++) {
        scheduledPouches +=
            MetricsEngine.deterministicTargetForDay(
              strategy: draft.strategy,
              baselinePouchesPerDay: draft.baselinePouchesPerDay,
              taperWeeks: draft.taperWeeks,
              pace: draft.pace,
              dayIndex: d,
            ) ??
            draft.baselinePouchesPerDay;
      }
      final baselineYearPouches = draft.baselinePouchesPerDay * 365;
      final savedRatio = baselineYearPouches > 0
          ? (1.0 - (scheduledPouches / baselineYearPouches)).clamp(0.0, 1.0)
          : 0.0;
      projectedAnnualSavings = (yearlySpend * savedRatio).round();
    }
    final previewContexts = _buildPreviewContexts();
    final activePreviewId =
        previewContexts.any((c) => c.id == _previewSelectedRoutineId)
        ? _previewSelectedRoutineId
        : previewContexts.first.id;
    final activePreviewCtx = previewContexts.firstWhere(
      (c) => c.id == activePreviewId,
      orElse: () => previewContexts.first,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Your personalized UNBOUND plan',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.mint.withValues(alpha: 0.45)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                MetricsEngine.descriptiveHabitSummary(draft),
                style: const TextStyle(
                  color: AppTheme.mint,
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Current spend: ${draft.currencySymbol}$yearlySpend/yr (${draft.currencySymbol}$monthlySpend/mo)',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (projectedAnnualSavings > 0) ...[
                const SizedBox(height: 4),
                Text(
                  'Potential 12-month savings: ~${draft.currencySymbol}$projectedAnnualSavings with ${draft.strategy.label}',
                  style: const TextStyle(
                    color: AppTheme.cyan,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              if (day0Target == null)
                const Text(
                  'Tracking-only mode: no daily cap while you map your real baseline.',
                  style: TextStyle(color: AppTheme.textSecondary),
                )
              else if (!showTaperControls)
                Text(
                  _strategy == GoalStrategy.immediateCessation
                      ? 'Target: 0 pouches / day starting today with full SOS & routine support.'
                      : 'Maintenance: 0 pouches / day — protect routines & log cravings honestly.',
                  style: const TextStyle(color: AppTheme.textSecondary),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: _PlanMilestonePill(
                        label: 'Day 1',
                        value: '$day0Target / day',
                        accent: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _PlanMilestonePill(
                        label: 'Week ${(draft.taperWeeks / 2).ceil()}',
                        value: '${midTarget ?? day0Target} / day',
                        accent: AppTheme.amber,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _PlanMilestonePill(
                        label: 'Week ${draft.taperWeeks}',
                        value: '${endTarget ?? 0} / day',
                        accent: AppTheme.cyan,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Your Living Habit Atlas (${previewContexts.length} routines mapped)',
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 15,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Tap any routine node to preview how DePouch isolates triggers. Selected: ${activePreviewCtx.name} — ${_matchedCopingTip(activePreviewCtx.id)}.',
          style: const TextStyle(
            fontSize: 12.5,
            color: AppTheme.textSecondary,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 10),
        HabitAtlasCanvas(
          contexts: previewContexts,
          selectedId: activePreviewId,
          onSelect: (ctx) => setState(() => _previewSelectedRoutineId = ctx.id),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Try UNBOUND Tactile Craving Relief',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.cyan.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'TOUCH TO TRY',
                      style: TextStyle(
                        color: AppTheme.cyan,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Drag across the canvas to physically unwind a craving before it peaks.',
                style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 148,
                width: double.infinity,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: DepouchMotionView(
                    key: ValueKey(
                      'onboarding_tactile_${_previewTactileMode.wireName}',
                    ),
                    assetId: DepouchMotionAsset.copingLab.id,
                    assetPath: DepouchMotionAsset.copingLab.assetPath,
                    artboardName: DepouchMotionAsset.copingLab.artboardName,
                    stateMachineName:
                        DepouchMotionAsset.copingLab.stateMachineName,
                    driveTicker: true,
                    alwaysDraw: true,
                    onBind: (vm, reduced) {
                      final w = MotionBindingWriter(vm);
                      w.setEnum('toolMode', _previewTactileMode.wireName);
                      w.setNumber('tensionLevel', 0.65);
                      w.setEnum('qualityTier', 'standard');
                      w.setBool('isPaused', false);
                      w.setBool('reducedMotion', reduced);
                      return w.missing;
                    },
                    fallbackBuilder: (_) => TactileCopingFallback(
                      mode: _previewTactileMode,
                      tensionLevel: 0.65,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final mode in CopingLabToolMode.values)
                    ChoiceChip(
                      label: Text(mode.wireName.toUpperCase()),
                      selected: _previewTactileMode == mode,
                      onSelected: (_) =>
                          setState(() => _previewTactileMode = mode),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (showTaperControls) ...[
          const SizedBox(height: 20),
          const Text(
            'Reduction pace',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final p in PlanPace.values)
                ChoiceChip(
                  label: Text(p.label),
                  selected: _pace == p,
                  onSelected: (_) => setState(() {
                    _pace = p;
                    _timelineManuallyAdjusted = false;
                    _taperWeeks = _recommendedTaperWeeks(p, _pouchesPerDay);
                    _planPulseSeq++;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _pace.description,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Target timeline',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                '$_taperWeeks weeks',
                style: const TextStyle(
                  color: AppTheme.mint,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          Slider(
            value: _taperWeeks.toDouble(),
            min: 2,
            max: 16,
            divisions: 14,
            activeColor: AppTheme.mint,
            onChanged: (v) => setState(() {
              _timelineManuallyAdjusted = true;
              _taperWeeks = v.round();
            }),
            onChangeEnd: (_) => setState(() => _planPulseSeq++),
          ),
        ],
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Discreet evening check-in reminder (8:00 PM)'),
          subtitle: const Text(
            'Optional. Quiet hours default to 10 PM – 8 AM.',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 12.5),
          ),
          value: _enableReminders,
          activeThumbColor: AppTheme.mint,
          onChanged: (v) => setState(() => _enableReminders = v),
        ),
        const SizedBox(height: 10),
        const Text(
          '100% private & local by default. No account required. DePouch is a habit tracker and behavioral tool, not medical advice.',
          style: TextStyle(
            color: AppTheme.textSecondary,
            fontSize: 12,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class _PlanMilestonePill extends StatelessWidget {
  const _PlanMilestonePill({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppTheme.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}
