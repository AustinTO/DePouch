import 'package:material_ui/material_ui.dart';
import 'package:rive/rive.dart';

import '../theme/app_theme.dart';
import 'depouch_motion_contracts.dart';
import 'depouch_motion_view.dart';
import 'motion_diagnostics.dart';
import 'rive_runtime_service.dart';

/// Development-only Motion Gallery for inspecting every DePouch: UNBOUND
/// Rive asset, interactive ViewModel bindings, reduced-motion behavior, and
/// live runtime diagnostics.
class MotionGalleryScreen extends StatefulWidget {
  const MotionGalleryScreen({super.key});

  @override
  State<MotionGalleryScreen> createState() => _MotionGalleryScreenState();
}

class _MotionGalleryScreenState extends State<MotionGalleryScreen> {
  DepouchMotionAsset _selected = DepouchMotionAsset.dailyBudgetRing;
  bool _reducedMotion = false;
  bool _isPaused = false;
  double _primarySlider = 0.45;
  double _secondarySlider = 0.6;
  int _modeIndex = 0;
  int _triggerCounter = 0;

  @override
  void initState() {
    super.initState();
    RiveRuntimeService.instance.ensureInitialized();
  }

  List<String> _bindForSelected(ViewModelInstance vm, bool reducedMotion) {
    final w = MotionBindingWriter(vm);
    w.setBool('reducedMotion', reducedMotion);
    w.setBool('isPaused', _isPaused);

    switch (_selected) {
      case DepouchMotionAsset.dailyBudgetRing:
        final target = 6.0;
        final used = (_primarySlider * 9).roundToDouble();
        w.setNumber('usedCount', used);
        w.setNumber('targetCount', target);
        w.setNumber('progressNorm', (used / target).clamp(0.0, 1.0));
        w.setNumber(
          'overTargetRatio',
          used > target ? ((used - target) / target).clamp(0.0, 1.0) : 0.0,
        );
        w.setBool('isTrackingOnly', false);
        w.setBool('isConfirmedDay', _modeIndex.isOdd);
        if (_triggerCounter > 0) w.fireTrigger('logPulse');
        break;
      case DepouchMotionAsset.pouchDissolution:
        const stages = DissolutionStage.values;
        w.setEnum('stage', stages[_modeIndex % stages.length].wireName);
        w.setNumber('dissolutionProgress', _primarySlider);
        w.setBool('useContinuousProgress', true);
        w.setNumber('tensionIntensity', _secondarySlider);
        w.setBool('interactiveScrub', true);
        if (_triggerCounter > 0) w.fireTrigger('beginDissolve');
        break;
      case DepouchMotionAsset.cravingWave:
        const phases = CravingBreathPhase.values;
        w.setEnum('sosMode', 'urgeSurfing');
        w.setEnum('breathPhase', phases[_modeIndex % phases.length].wireName);
        w.setNumber('breathPhaseProgress', _primarySlider);
        w.setNumber('timerProgress', _secondarySlider);
        w.setNumber('urgeIntensity', _secondarySlider);
        w.setBool('isRunning', !_isPaused);
        w.setBool('drivingSafeMode', false);
        break;
      case DepouchMotionAsset.copingLab:
        const tools = CopingLabToolMode.values;
        w.setEnum('toolMode', tools[_modeIndex % tools.length].wireName);
        w.setNumber('tensionLevel', _secondarySlider);
        w.setEnum('qualityTier', 'standard');
        if (_triggerCounter > 0) w.fireTrigger('pulseCenter');
        break;
      case DepouchMotionAsset.freedomIdentity:
        w.setNumber('seed', 1042);
        w.setNumber('maturity', _primarySlider);
        w.setNumber('coherence', _secondarySlider);
        w.setNumber('reclaimedRoutines', (_primarySlider * 6).roundToDouble());
        w.setNumber('confirmedZeroDays', (_primarySlider * 30).roundToDouble());
        w.setEnum('qualityTier', 'standard');
        break;
      case DepouchMotionAsset.planReveal:
        w.setNumber('stepIndex', (_modeIndex % 4).toDouble());
        w.setNumber(
          'selectedRoutineCount',
          (_primarySlider * 6).roundToDouble(),
        );
        w.setBool('isCommitted', _primarySlider > 0.8);
        if (_triggerCounter > 0) w.fireTrigger('assemblePlan');
        break;
      case DepouchMotionAsset.freedomRehearsal:
        w.setEnum(
          'rehearsalStatus',
          _primarySlider > 0.65 ? 'completed' : 'accepted',
        );
        w.setEnum('outcome', _primarySlider > 0.65 ? 'noUse' : 'unknown');
        w.setNumber('difficulty', 3);
        if (_triggerCounter > 0) w.fireTrigger('completeTransform');
        break;
      case DepouchMotionAsset.milestoneRelease:
        const tiers = MilestoneTier.values;
        w.setEnum('milestoneTier', tiers[_modeIndex % tiers.length].wireName);
        w.setBool('isUnlocked', _primarySlider > 0.3);
        w.setNumber('confirmedZeroDays', (_primarySlider * 30).roundToDouble());
        if (_triggerCounter > 0) w.fireTrigger('releaseBurst');
        break;
      case DepouchMotionAsset.habitAtlas:
        w.setNumber('visibleCount', (_primarySlider * 8).roundToDouble());
        w.setNumber('selectedIndex', (_modeIndex % 8).toDouble());
        w.setBool('showBuiltInLabels', true);
        break;
      case DepouchMotionAsset.cravingRadar:
        w.setBool('hasAnyPatterns', _primarySlider > 0.15);
        w.setBool('showUseChannel', true);
        w.setBool('showCravingChannel', true);
        w.setNumber('peakWindowHour', 14);
        w.setEnum('peakEvidenceLevel', 'recurring');
        break;
      case DepouchMotionAsset.insightBeacon:
        w.setEnum(
          'insightType',
          _modeIndex.isEven ? 'adaptiveProposal' : 'cravingRadar',
        );
        w.setBool('hasUnread', _primarySlider > 0.3);
        break;
      case DepouchMotionAsset.launchSplash:
        if (_triggerCounter > 0) w.fireTrigger('replay');
        break;
    }
    return w.missing;
  }

  @override
  Widget build(BuildContext context) {
    final diag = MotionDiagnostics.instance;

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(title: const Text('UNBOUND Motion Gallery (Dev)')),
      body: AnimatedBuilder(
        animation: diag,
        builder: (context, _) {
          final key = '${_selected.id}:${_selected.artboardName}';
          final surface = diag.surfaces[key];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Asset selector
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: DepouchMotionAsset.values.map((asset) {
                    final selected = asset == _selected;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(asset.title),
                        selected: selected,
                        onSelected: (_) => setState(() {
                          _selected = asset;
                          _triggerCounter = 0;
                        }),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 16),

              // Stage
              Container(
                height: 280,
                decoration: BoxDecoration(
                  color: const Color(0xFF050505),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: DepouchMotionView(
                  key: ValueKey('${_selected.id}_$_triggerCounter'),
                  assetId: _selected.id,
                  assetPath: _selected.assetPath,
                  artboardName: _selected.artboardName,
                  stateMachineName: _selected.stateMachineName,
                  reducedMotion: _reducedMotion,
                  driveTicker: _selected.usesGpuCanvas,
                  alwaysDraw: _selected.usesGpuCanvas,
                  onBind: _bindForSelected,
                  fallbackBuilder: (ctx) => Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _selected.usesGpuCanvas
                              ? Icons.auto_awesome
                              : Icons.blur_circular,
                          color: const Color(0xFF00D4ED),
                          size: 40,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _selected.title,
                          style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          surface?.fallbackReason ?? 'Fallback active',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Interactive controls
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Interactive Bindings',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Primary Value: ${_primarySlider.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      Slider(
                        value: _primarySlider,
                        onChanged: (v) => setState(() => _primarySlider = v),
                      ),
                      Text(
                        'Secondary / Tension: ${_secondarySlider.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      Slider(
                        value: _secondarySlider,
                        onChanged: (v) => setState(() => _secondarySlider = v),
                      ),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          FilterChip(
                            label: const Text('Reduced Motion'),
                            selected: _reducedMotion,
                            onSelected: (v) =>
                                setState(() => _reducedMotion = v),
                          ),
                          FilterChip(
                            label: const Text('Paused'),
                            selected: _isPaused,
                            onSelected: (v) => setState(() => _isPaused = v),
                          ),
                          ActionChip(
                            label: Text('Mode: $_modeIndex'),
                            onPressed: () => setState(
                              () => _modeIndex = (_modeIndex + 1) % 6,
                            ),
                          ),
                          ActionChip(
                            label: const Text('Fire Trigger'),
                            onPressed: () => setState(() => _triggerCounter++),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Runtime Diagnostics
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Runtime Diagnostics',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _diagRow('Init Attempted', '${diag.initAttempted}'),
                      _diagRow('Init Succeeded', '${diag.initSucceeded}'),
                      _diagRow(
                        'Factory.rive.isSupported',
                        '${diag.factorySupported}',
                      ),
                      _diagRow(
                        'Active Controllers',
                        '${diag.activeControllers}',
                      ),
                      if (diag.initError != null)
                        _diagRow('Init Error', diag.initError!),
                      const Divider(height: 18),
                      _diagRow('Asset Path', _selected.assetPath),
                      _diagRow('Artboard', _selected.artboardName),
                      _diagRow('StateMachine', _selected.stateMachineName),
                      _diagRow('Loaded', '${surface?.loaded ?? false}'),
                      _diagRow(
                        'Using Fallback',
                        '${surface?.usingFallback ?? true}',
                      ),
                      _diagRow(
                        'Attempted Repaints',
                        '${surface?.attemptedFrames ?? 0}',
                      ),
                      _diagRow(
                        'Active Advances',
                        '${surface?.advanceFrames ?? 0}',
                      ),
                      _diagRow(
                        'Pointer Events',
                        '${surface?.pointerEvents ?? 0}',
                      ),
                      _diagRow(
                        'Missing Bindings',
                        surface?.missingBindings.isEmpty ?? true
                            ? 'None'
                            : surface!.missingBindings.join(', '),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _diagRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 165,
            child: Text(
              label,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
